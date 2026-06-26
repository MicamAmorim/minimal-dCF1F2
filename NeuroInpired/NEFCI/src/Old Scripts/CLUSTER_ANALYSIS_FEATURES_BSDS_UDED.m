%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% CLUSTER_ANALYSIS_FEATURES_BSDS_UDED.m
% Autor: adaptado para Miqueias Amorim (2026-01-11)
%
% OBJETIVO
% 1) Carregar results_table_full.mat / summary_table.mat (já gerados)
% 2) Extrair vetores de características interpretáveis (textura, contraste,
%    nitidez, densidade de bordas, orientação, etc.) para cada imagem
% 3) Pré-processar (limpeza, padronização, redundância, PCA)
% 4) Agrupar imagens (clustering) + gráficos e interpretação (baixo/alto)
% 5) Copiar imagens para subpastas por cluster
% 6) Criar tabela final: [ClusterID, Mode(BestMethod), Nimages, ...]
%
% SAÍDAS (em output_root/FeatureClustering/)
% - features_table.mat / features_table.csv
% - clustering_results.mat / final_cluster_method_table.csv
% - subpastas clusters/cluster_XX/ com cópia das imagens
% - plots: pca_scatter.png, silhouette.png, feature_profiles.png
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

clc; clearvars; close all;
rng(0);

%% ================== CONFIGURAÇÕES (AJUSTE AQUI) =========================
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/UDED/dataset';
output_root  = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/UDED/ResearchData/D_XCE_FNA';

img_folder   = fullfile(dataset_root,'images/test/');
fold_tables  = fullfile(output_root,'tables');

results_table_path = fullfile(fold_tables,'results_table_full.mat');
summary_table_path = fullfile(fold_tables,'summary_table.mat');

% Pasta de saída desta análise
out_feat_root   = fullfile(output_root,'FeatureClustering');
out_clusters    = fullfile(out_feat_root,'clusters');
out_plots       = fullfile(out_feat_root,'plots');
cellfun(@(p) ~exist(p,'dir') && mkdir(p), {out_feat_root,out_clusters,out_plots});

% Extensão das imagens
img_ext = '*.png'; % ajuste se necessário

% Clustering
Kmin = 2; Kmax = 10;              % faixa para escolher K
pca_var_keep = 0.95;              % reter 95% da variância no PCA
corr_drop_thr = 0.95;             % remover features altamente correlacionadas
min_cluster_size_warn = 5;        % aviso se cluster muito pequeno

%% ================== CARREGAR TABELAS EXISTENTES =========================
assert(isfile(results_table_path), "Não achei: %s", results_table_path);
assert(isfile(summary_table_path), "Não achei: %s", summary_table_path);

S = load(results_table_path,'results_table');
results_table = S.results_table;

S2 = load(summary_table_path,'summary_table');
summary_table = S2.summary_table; %#ok<NASGU>  % (não é obrigatório no pipeline)

% Lista de imagens (base)
img_files = dir(fullfile(img_folder,img_ext));
assert(~isempty(img_files), "Nenhuma imagem encontrada em: %s", img_folder);

% Normalizar nomes de imagem conforme sua tabela (File = img_base)
img_bases = cell(numel(img_files),1);
for i=1:numel(img_files)
    [~,b,~] = fileparts(img_files(i).name);
    img_bases{i} = b;
end

%% ================== DEFINIR "BEST METHOD" POR IMAGEM ====================
% A tabela results_table tem colunas:
% smooth, T_norm, aggFun, colorAgg, File, Residuals (1x3: Prec, Rec, F)
%
% Vamos construir uma string única do método e achar o melhor (max F) por imagem.

method_id = strcat( string(results_table.smooth), "_", ...
                    string(results_table.aggFun), "_", ...
                    string(results_table.T_norm), "_", ...
                    string(results_table.colorAgg) );

% Extrair F de Residuals
% (Residuals pode estar como double row, ou cell contendo row)
Res = results_table.Residuals;
if iscell(Res)
    ResM = cell2mat(Res);
else
    ResM = Res;
end
Fcol = ResM(:,3);

best_method_map = containers.Map();  % key: img_base, value: best_method_string

for i=1:numel(img_bases)
    b = img_bases{i};
    idx = strcmp(results_table.File, b);
    if ~any(idx)
        % Caso raro: imagem está no folder mas não está na tabela
        continue;
    end
    [~,mx] = max(Fcol(idx));
    cand_methods = method_id(idx);
    best_method_map(b) = char(cand_methods(mx));
end

%% ================== EXTRAÇÃO DE FEATURES POR IMAGEM =====================
% Features interpretáveis (todas calculadas na imagem):
% - Luminância: mean, std, rms contrast, p05-p95
% - Entropia global
% - Textura: GLCM contrast/homogeneity/energy/correlation (se disponível)
% - "LBP-like" simples (fallback se não quiser toolbox)
% - Nitidez: var(Laplacian), Tenengrad (energia gradiente)
% - Densidade de bordas: % pixels gradiente > thr
% - Orientação: anisotropia/ coerência via estrutura-tensor
% - Cor: colorfulness (se RGB)
%
% Saída: table com uma linha por imagem.

fprintf("Extraindo features de %d imagens...\n", numel(img_files));

feat_rows = cell(numel(img_files),1);
for i=1:numel(img_files)
    img_path = fullfile(img_folder, img_files(i).name);
    [~,img_base,~] = fileparts(img_files(i).name);

    I = im2double(imread(img_path));
    if size(I,3) == 3
        Ig = rgb2gray(I);
    else
        Ig = I;
        I = repmat(Ig,1,1,3); % para métricas de cor simples
    end

    f = extractImageFeaturesInterpretable(I, Ig);
    f.File = string(img_base);
    feat_rows{i} = f;
end

features_table = struct2table(vertcat(feat_rows{:}));

% Salvar tabela de features
save(fullfile(out_feat_root,'features_table.mat'),'features_table','-v7.3');
writetable(features_table, fullfile(out_feat_root,'features_table.csv'));

%% ================== PRÉ-PROCESSAMENTO (LIMPEZA / ZSCORE) ================
% Matriz X (n x d) e nomes
feat_names = features_table.Properties.VariableNames;
feat_names(strcmp(feat_names,'File')) = [];
X = features_table{:, feat_names};
X = double(X);

% Tratar NaN/Inf (substituir por mediana da coluna)
for j=1:size(X,2)
    col = X(:,j);
    bad = ~isfinite(col);
    if any(bad)
        med = median(col(~bad));
        col(bad) = med;
        X(:,j) = col;
    end
end

% Remover features quase constantes
stdX = std(X,0,1);
keep = stdX > 1e-8;
X = X(:,keep);
feat_names = feat_names(keep);

% Padronizar
Xz = zscore(X);

% Remover redundância por correlação alta
C = corr(Xz);
to_drop = false(1,size(C,1));
for a=1:size(C,1)
    if to_drop(a), continue; end
    for b=a+1:size(C,2)
        if abs(C(a,b)) >= corr_drop_thr
            to_drop(b) = true;
        end
    end
end
Xz = Xz(:,~to_drop);
feat_names = feat_names(~to_drop);

%% ================== PCA (REPRESENTATIVIDADE) ============================
[coeff,score,latent,~,explained,mu] = pca(Xz,'Centered',true);
cumExpl = cumsum(explained)/100;
npc = find(cumExpl >= pca_var_keep, 1, 'first');
Z = score(:,1:npc);

fprintf("PCA: %d componentes retêm %.1f%% da variância.\n", npc, 100*cumExpl(npc));

%% ================== ESCOLHER K COM SILHOUETTE + KMEANS ==================
Klist = Kmin:Kmax;
silMean = nan(numel(Klist),1);
allIdx = cell(numel(Klist),1);

opts = statset('MaxIter',200,'Display','off');
for t=1:numel(Klist)
    k = Klist(t);
    idx = kmeans(Z,k,'Replicates',10,'Options',opts,'Distance','sqeuclidean');
    s = silhouette(Z, idx);
    silMean(t) = mean(s);
    allIdx{t} = idx;
end

[~,bestT] = max(silMean);
Kbest = Klist(bestT);
idx = allIdx{bestT};

fprintf("K escolhido por silhouette: K = %d (sil=%.3f)\n", Kbest, silMean(bestT));

% Plot silhouette vs K
fig = figure('Visible','off'); %#ok<NASGU>
plot(Klist, silMean, '-o','LineWidth',1.5);
xlabel('K'); ylabel('Silhouette média'); grid on;
title('Seleção de K por Silhouette (PCA space)');
saveas(gcf, fullfile(out_plots,'silhouette_vs_K.png'));
close(gcf);

%% ================== GRÁFICO PCA 2D (VISUALIZAÇÃO) =======================
if size(Z,2) >= 2
    fig = figure('Visible','off'); %#ok<NASGU>
    gscatter(Z(:,1), Z(:,2), idx);
    xlabel('PC1'); ylabel('PC2'); grid on;
    title(sprintf('Clusters em PCA (K=%d)', Kbest));
    saveas(gcf, fullfile(out_plots,'pca_scatter.png'));
    close(gcf);
end

%% ================== INTERPRETAÇÃO LINGUÍSTICA POR CLUSTER ===============
% Vamos criar um "perfil" por cluster com base nas médias das features Z-score
% (Xz) e rotular cada feature como: baixa / média / alta usando tercis.
Xz_used = Xz; % já limpo e sem redundância
n = size(Xz_used,1);

cluster_profiles = zeros(Kbest, size(Xz_used,2));
cluster_sizes = zeros(Kbest,1);

for c=1:Kbest
    mask = (idx==c);
    cluster_sizes(c) = sum(mask);
    cluster_profiles(c,:) = mean(Xz_used(mask,:),1);
end

% Tercis globais das médias de cluster por feature
% (para rotular cluster: baixa/média/alta em cada feature)
labels = strings(Kbest, numel(feat_names));
for j=1:numel(feat_names)
    v = cluster_profiles(:,j);
    q1 = quantile(v, 1/3);
    q2 = quantile(v, 2/3);
    for c=1:Kbest
        if v(c) <= q1
            labels(c,j) = "baixa";
        elseif v(c) <= q2
            labels(c,j) = "média";
        else
            labels(c,j) = "alta";
        end
    end
end

% Plot "perfil" (média zscore) por cluster (heatmap)
fig = figure('Visible','off'); %#ok<NASGU>
imagesc(cluster_profiles);
colorbar; grid off;
xlabel('Features'); ylabel('Clusters');
title('Perfis (média z-score) por cluster');
set(gca,'XTick',1:numel(feat_names),'XTickLabel',feat_names,'XTickLabelRotation',90);
set(gca,'YTick',1:Kbest);
saveas(gcf, fullfile(out_plots,'feature_profiles_heatmap.png'));
close(gcf);

% Salvar perfil interpretável em tabela
profile_table = table((1:Kbest)', cluster_sizes, 'VariableNames', {'Cluster','N'});
for j=1:numel(feat_names)
    profile_table.(feat_names{j}) = cluster_profiles(:,j);
    profile_table.(sprintf('%s_label',feat_names{j})) = labels(:,j);
end
writetable(profile_table, fullfile(out_feat_root,'cluster_feature_profiles.csv'));
save(fullfile(out_feat_root,'cluster_feature_profiles.mat'),'profile_table','-v7.3');

%% ================== COPIAR IMAGENS PARA SUBPASTAS POR CLUSTER ===========
fprintf("Copiando imagens para subpastas por cluster...\n");
for c=1:Kbest
    cdir = fullfile(out_clusters, sprintf('cluster_%02d', c));
    if ~exist(cdir,'dir'), mkdir(cdir); end
end

for i=1:numel(img_files)
    [~,img_base,ext] = fileparts(img_files(i).name);
    c = idx(i);
    src = fullfile(img_folder, img_files(i).name);
    dst = fullfile(out_clusters, sprintf('cluster_%02d', c), [img_base ext]);
    try
        copyfile(src,dst);
    catch
        warning("Falha ao copiar: %s", src);
    end
end

% Aviso de clusters pequenos (pode indicar K grande)
small = find(cluster_sizes < min_cluster_size_warn);
if ~isempty(small)
    warning("Clusters muito pequenos detectados: %s", mat2str(small));
end

%% ================== TABELA FINAL: CLUSTER -> MODA DO MELHOR MÉTODO ======
% Para cada cluster, pegamos as imagens do cluster, consultamos best_method_map
% e calculamos a moda (método mais frequente como melhor naquele cluster).

final_rows = [];
for c=1:Kbest
    mask = idx==c;
    bases_c = img_bases(mask);

    best_methods_c = strings(numel(bases_c),1);
    has = false(numel(bases_c),1);

    for k=1:numel(bases_c)
        b = bases_c{k};
        if isKey(best_method_map, b)
            best_methods_c(k) = string(best_method_map(b));
            has(k) = true;
        end
    end

    best_methods_c = best_methods_c(has);
    if isempty(best_methods_c)
        mode_method = "";
    else
        mode_method = mode(categorical(best_methods_c));
        mode_method = string(mode_method);
    end

    % Top-3 métodos mais frequentes (opcional, ajuda análise)
    top3 = "";
    if ~isempty(best_methods_c)
        cats = categories(categorical(best_methods_c));
        counts = countcats(categorical(best_methods_c));
        [~,ord] = sort(counts,'descend');
        ord = ord(1:min(3,numel(ord)));
        top3 = strjoin(string(cats(ord))," | ");
    end

    final_rows = [final_rows;
        table(c, sum(mask), mode_method, top3, ...
            'VariableNames', {'Cluster','Nimages','ModeBestMethod','Top3BestMethods'})]; %#ok<AGROW>
end

% Salvar tabela final
save(fullfile(out_feat_root,'final_cluster_method_table.mat'),'final_rows','-v7.3');
writetable(final_rows, fullfile(out_feat_root,'final_cluster_method_table.csv'));

fprintf("\nDONE.\n- Features: %s\n- Clusters: %s\n- Tabela final: %s\n", ...
    fullfile(out_feat_root,'features_table.csv'), ...
    out_clusters, ...
    fullfile(out_feat_root,'final_cluster_method_table.csv'));

%% ===================== FUNÇÕES AUXILIARES ===============================

function f = extractImageFeaturesInterpretable(Irgb, Ig)
% Retorna struct com features interpretáveis para uma imagem.
% Irgb: double [0,1] (HxWx3) | Ig: double [0,1] (HxW)

    f = struct();

    % -------- Estatísticas básicas (luminância) --------
    v = Ig(:);
    f.gray_mean = mean(v);
    f.gray_std  = std(v);
    f.gray_p05  = prctile(v,5);
    f.gray_p95  = prctile(v,95);
    f.gray_range_p05_p95 = f.gray_p95 - f.gray_p05;
    f.contrast_rms = sqrt(mean((v - mean(v)).^2));

    % -------- Entropia --------
    % Usa entropia (Image Processing Toolbox) se existir; senão, aproxima via hist
    if exist('entropy','file')
        f.entropy = entropy(Ig);
    else
        nb = 256;
        h = histcounts(Ig, nb, 'Normalization','probability');
        h(h<=0) = [];
        f.entropy = -sum(h.*log2(h));
    end

    % -------- Gradiente / bordas --------
    [Gx,Gy] = imgradientxy(Ig,'sobel');
    Gmag = hypot(Gx,Gy);
    f.grad_mean = mean(Gmag(:));
    f.grad_std  = std(Gmag(:));
    f.tenengrad = mean(Gmag(:).^2);

    % Densidade de bordas (limiar relativo)
    thr = prctile(Gmag(:), 90);
    f.edge_density = mean(Gmag(:) > thr);

    % -------- Nitidez (Laplaciano) --------
    L = imfilter(Ig, [0 1 0; 1 -4 1; 0 1 0], 'replicate');
    f.var_laplacian = var(L(:));

    % -------- Estrutura / anisotropia (tensor de estrutura) --------
    % Coerência: (lambda1 - lambda2)/(lambda1 + lambda2)
    % alto => orientações consistentes; baixo => textura isotrópica
    J11 = imgaussfilt(Gx.^2, 1);
    J22 = imgaussfilt(Gy.^2, 1);
    J12 = imgaussfilt(Gx.*Gy, 1);
    tr  = J11 + J22;
    det = J11.*J22 - J12.^2;
    tmp = max(tr.^2 - 4*det, 0);
    l1 = 0.5*(tr + sqrt(tmp));
    l2 = 0.5*(tr - sqrt(tmp));
    coh = (l1 - l2) ./ (l1 + l2 + eps);
    f.orientation_coherence = mean(coh(:));
    f.orientation_coherence_std = std(coh(:));

    % -------- Textura GLCM (se disponível) --------
    if exist('graycomatrix','file') && exist('graycoprops','file')
        % Quantiza para 8 bits
        Iq = uint8(round(Ig*255));
        offsets = [0 1; -1 1; -1 0; -1 -1];
        glcm = graycomatrix(Iq,'Offset',offsets,'Symmetric',true);
        props = graycoprops(glcm, {'Contrast','Homogeneity','Energy','Correlation'});
        f.glcm_contrast     = mean(props.Contrast);
        f.glcm_homogeneity  = mean(props.Homogeneity);
        f.glcm_energy       = mean(props.Energy);
        f.glcm_correlation  = mean(props.Correlation);
    else
        % Fallback simples: variância local média (proxy de textura)
        k = ones(7,7)/49;
        mu = imfilter(Ig,k,'replicate');
        mu2 = imfilter(Ig.^2,k,'replicate');
        locVar = max(mu2 - mu.^2, 0);
        f.local_variance_mean = mean(locVar(:));
        f.local_variance_std  = std(locVar(:));
        % placeholders (mantém consistência)
        f.glcm_contrast     = f.local_variance_mean;
        f.glcm_homogeneity  = 1/(1+f.local_variance_mean);
        f.glcm_energy       = mean(mu(:).^2);
        f.glcm_correlation  = 0;
    end

    % -------- LBP-like (simples e interpretável) --------
    % Mede "microtextura": taxa de mudanças locais.
    % (não é LBP clássico completo; é proxy robusto)
    Ipad = padarray(Ig,[1 1],'replicate','both');
    center = Ipad(2:end-1,2:end-1);
    neigh = cat(3, ...
        Ipad(1:end-2,1:end-2), Ipad(1:end-2,2:end-1), Ipad(1:end-2,3:end), ...
        Ipad(2:end-1,3:end),   Ipad(3:end,3:end),     Ipad(3:end,2:end-1), ...
        Ipad(3:end,1:end-2),   Ipad(2:end-1,1:end-2));
    bits = neigh > center;
    f.microtexture_rate = mean(bits(:)); % ~ "granularidade" (maior => mais textura fina)

    % -------- Cor (colorfulness) --------
    R = Irgb(:,:,1); G = Irgb(:,:,2); B = Irgb(:,:,3);
    rg = R - G;
    yb = 0.5*(R + G) - B;
    f.colorfulness = sqrt(var(rg(:)) + var(yb(:))) + 0.3*sqrt(mean(rg(:))^2 + mean(yb(:))^2);

    % -------- Saturação média (HSV) --------
    hsv = rgb2hsv(Irgb);
    f.sat_mean = mean(hsv(:,:,2),'all');
    f.val_mean = mean(hsv(:,:,3),'all');
end
