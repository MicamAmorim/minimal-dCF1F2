%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT v2 – Código 1 estendido com funcionalidades do Código 2
% Autor: adaptado para Miqueias Amorim (2025‑05‑17)
% ------------------------------------------------------------------------
% • Suavização pré‑Canny (opções: none | gauss | mshift | grav) com cache .jpg
% • Estrutura de saídas granular (Canny mat / sm / Aggregations / tables)
% • Lista completa de 21 T‑normas habilitada
% • Cache de mapas Canny: limiar, método de suavização, T‑norma, função, colorAgg
% • showProgressInfo para ETA detalhado
% • Suporte a mean‑shift e gravitational mean‑shift
% • Segunda tabela com estatísticas médias / medianas por combinação
% ------------------------------------------------------------------------
% OBS:  ◦ Requer funções auxiliares: imSmoother, Fagg, Diss, powerMeasure,
%         ComparisonResiduals, getBoundaries, showProgressInfo, mediaMedianaResiduals
%       ◦ Ajuste os caminhos abaixo conforme o seu ambiente
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%% ENVIRONMENT SET‑UP ------------------------------------------------------
clc; clearvars; close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';
addpath(KITT_COMP_MEASURES_PATH, KITT_IMP_PATH, EXTERNAL_PATH);

%% Pastas principais -------------------------------------------------------
dataset_root   = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/';
output_root    = 'D:/EdgeDetection_Agg/Ensemble-Cross-Agg/ResearchData/Granular';

img_folder     = fullfile(dataset_root, 'images/test');
gt_folder      = fullfile(dataset_root, 'ground_truth/test');

% Estrutura fixa de saídas
fold_canny_mat = fullfile(output_root, 'Canny_mat');      % Canny intermediário
fold_sm        = fullfile(output_root, 'sm');             % imagens suavizadas
fold_aggs      = fullfile(output_root, 'Aggregations');   % bordas e mapas finais
fold_tables    = fullfile(output_root, 'tables');         % resultados .mat
cellfun(@(p) ~exist(p,'dir') && mkdir(p), {fold_canny_mat,fold_sm,fold_aggs,fold_tables});

%% Parametrização geral ----------------------------------------------------
smoothingMethods   = {'none'};%,'gauss','mshift','grav'};      % escolha livre
sigma              = 2;                                     % gauss σ
spatialSupport     = 7; tonalSupport = 7; stopCondition = .1; % mean‑shift
% gravitational parameters
grav.iterations = 20; grav.minDistInfFactor = 0.3; grav.gConst = 0.01;
grav.colorFactor = 3; grav.colorMetric = 'euc'; grav.posMetric = 'euc';

T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv',...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC',...
           'FNA','FNA2','FIM','FIP'};%

aggregationFunctions = {'CT-CF','CC','D-XC','D-XCE','D-F','D-XCF1F2','D-CF1F2',};
colorAggList = {'SqSum','max','mean'};%
dissimilarity = 'abs_diff';

% Canny thresholds (high/low ratio interno da função canny)
init_value = 1.0; f_value = 2.25; inc = 0.25;              % 1:0.25:2.25

canny_table_out = true;  canny_feat_out = true;

aggregatedAlread = false;

%% Preparação das tabelas --------------------------------------------------
results_table = table();        % métricas de cada RUN
canny_table   = table();        % métricas individuais dos mapas Canny

%% Listagem de imagens -----------------------------------------------------
img_files = dir(fullfile(img_folder, '*.jpg'));

%% Cálculo do total de passos para ETA ------------------------------------
Nsteps = numel(T_norms)*numel(aggregationFunctions)*numel(colorAggList)* ...
         numel(smoothingMethods)*numel(img_files);
step_counter = 0; totalElapsed = 0; stepStart = tic;


%% LOOPS PRINCIPAIS ========================================================
for sm = 1:numel(smoothingMethods)
    smoothingMethod = smoothingMethods{sm};

    for agg = 1:numel(aggregationFunctions)
        aggregationFunction = aggregationFunctions{agg};
        for ca = 1:numel(colorAggList)
            colorAgg = colorAggList{ca};
            for tn = 1:numel(T_norms)
                Tn = T_norms{tn};
                % Para D-XCF1F2 e D-CF1F2 definimos pares
                Tn1 = 'GL'; Tn2 = 'AVG';

                for im = 1:numel(img_files)
                    step_counter = step_counter + 1;
                    img_name = img_files(im).name;
                    [totalElapsed, stepStart] = showProgressInfo( ...
                                                                    tn, im,              ... % índice da T-norma e da imagem
                                                                    Tn, img_name,        ... % nome da T-norma e do arquivo
                                                                    Nsteps, step_counter,...
                                                                    totalElapsed, stepStart);
                    %% Caminhos específicos da imagem -------------------
                    
                    [~, img_base, ~] = fileparts(img_name); 

                    img_path = fullfile(img_folder, img_name);
                    gt_path  = fullfile(gt_folder, [img_base '.mat']);
                    if ~isfile(gt_path), warning('GT não encontrado: %s', gt_path); continue; end

                    % Sub‑pastas dedicadas
                    fold_canny_img = fullfile(fold_canny_mat, img_base); if ~exist(fold_canny_img,'dir'), mkdir(fold_canny_img); end
                    fold_sm_img   = fullfile(fold_sm, img_base);        if ~exist(fold_sm_img,'dir'), mkdir(fold_sm_img); end
                    fold_aggs_cfg = fullfile(fold_aggs, sprintf('%s_%s_%s_%s', aggregationFunction, Tn, colorAgg, smoothingMethod), img_base);
                    if ~exist(fold_aggs_cfg,'dir'), mkdir(fold_aggs_cfg); end
                    
                    agg_file = fullfile(fold_aggs_cfg, ['map_' img_base '.jpg']);
                    edge_file = fullfile(fold_aggs_cfg, ['agg_' img_base '.jpg']);
                    if exist(fullfile(fold_aggs_cfg, ['map_' img_base '.jpg']),'file');
                        aggregated = im2double(imread(agg_file));
                        imBdry     = imread(edge_file);
                        aggregatedAlread = true;
                    else 
                        aggregatedAlread = false;
                    end

                    %% Ground‑truth ------------------------------------
                    S = load(gt_path); gt_field = fieldnames(S); gtImage = S.(gt_field{1});
                    
                    %% Leitura + suavização (apenas 1x) ----------------
                    if ~aggregatedAlread
                        img_rgb = im2double(imread(img_path));
                        switch smoothingMethod
                            case 'none'
                                red_sm = img_rgb(:,:,1); green_sm = img_rgb(:,:,2); blue_sm = img_rgb(:,:,3);
                            case 'gauss'
                                red_sm = imSmoother(img_rgb(:,:,1),'gauss',sigma);
                                green_sm = imSmoother(img_rgb(:,:,2),'gauss',sigma);
                                blue_sm = imSmoother(img_rgb(:,:,3),'gauss',sigma);
                            case 'mshift'
                                red_sm = imSmoother(img_rgb(:,:,1)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                                green_sm = imSmoother(img_rgb(:,:,2)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                                blue_sm = imSmoother(img_rgb(:,:,3)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                            case 'grav'
                                red_sm = imSmoother(img_rgb(:,:,1),'grav',grav);
                                green_sm = imSmoother(img_rgb(:,:,2),'grav',grav);
                                blue_sm = imSmoother(img_rgb(:,:,3),'grav',grav);
                        end
                        % Salva suavizados se não existe (jpg)
                        if ~strcmp(smoothingMethod,'none')
                            sm_tag = sprintf('sm-%s', smoothingMethod);
                            if strcmp(smoothingMethod,'gauss'), sm_tag = sprintf('%s-%.1f', sm_tag, sigma); end
                            red_file   = fullfile(fold_sm_img, [sm_tag '-red.jpg']);
                            if ~exist(red_file,'file')
                                imwrite(red_sm, red_file);
                                imwrite(green_sm, strrep(red_file,'red','green'));
                                imwrite(blue_sm,  strrep(red_file,'red','blue'));
                            end
                        end
    
                        %% LOOP LIMIARES CANNY ------------------------------
                        matrix_t = [];
                        for thr = init_value:inc:f_value
                            mat_name = sprintf('%0.2f_%s_%s_%s_%s_%s.mat', thr, smoothingMethod, Tn, aggregationFunction, colorAgg, img_base);
                            mat_path = fullfile(fold_canny_img, mat_name);
                            if canny_feat_out && isfile(mat_path)
                                load(mat_path,'imgFeat');
                            else
                                [f1,~,~] = canny(red_sm, thr);
                                [f2,~,~] = canny(green_sm, thr);
                                [f3,~,~] = canny(blue_sm, thr);
                                switch colorAgg
                                    case 'SqSum', imgFeat = sqrt(sum(cat(3,f1,f2,f3).^2,3));
                                    case 'max',   imgFeat = max(cat(3,f1,f2,f3),[],3);
                                    case 'mean',  imgFeat = mean(cat(3,f1,f2,f3),3);
                                end
                                imgFeat = imgFeat / max(imgFeat(:)+eps);
                                if canny_feat_out, save(mat_path,'imgFeat'); end
                            end
                            matrix_t = cat(3,matrix_t,imgFeat);
    
                            % Métricas individuais Canny ------------------
                            if canny_table_out
                                [~,cannyBin] = getBoundaries(imgFeat,inf);
                                cannyBin = logical(cannyBin/255);
                                res = ComparisonResiduals('ejBCM-F',cannyBin,gtImage,0.025);
                                res = sortrows(res, size(res,2), 'descend');
                                canny_table = [canny_table;
                                    table({smoothingMethod},{thr},{Tn},{aggregationFunction},{colorAgg},{img_base},res(1,:), ...
                                          'VariableNames',{'smooth','thr','T_norm','aggFun','colorAgg','File','Residuals'})];
                            end
                        end % thresh loop
    
                        %% INTEGRAL / AGREGAÇÃO -----------------------------
                        N = size(matrix_t,3); if N<2, warning('N<2, skip %s',img_base); continue; end
                        imgPwinOrd = sort(matrix_t,3,'ascend');
                        measureWeights = powerMeasure(N,0.5); % fixo, pois versão v2 mantém power loop externo removido
                        measureWeights = permute(measureWeights,[1 3 2]);
                        switch aggregationFunction
                            case 'CT-CF'
                                aggregated = imgPwinOrd(:,:,1) + sum(Fagg(imgPwinOrd(:,:,2:N)-imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3);
                            case 'CC'
                                aggregated = min(1,imgPwinOrd(:,:,1)+sum(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn)-Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3));
                            case 'D-XC'
                                aggregated = imgPwinOrd(:,:,1)+sum(Fagg(Diss(0,measureWeights(:,:,2:end),dissimilarity),Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity),Tn),3);
                            case 'D-XCE'
                                aggregated = imgPwinOrd(:,:,1)+sum(Diss(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn),Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn),dissimilarity),3);
                            case 'D-F'
                                aggregated = imgPwinOrd(:,:,1)+sum(Fagg(Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity),measureWeights(:,:,2:end),Tn),3);
                            case 'D-XCF1F2'
                                aggregated = imgPwinOrd(:,:,1)+sum(Diss(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn1),Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn2),dissimilarity),3);
                            case 'D-CF1F2'
                                aggregated = imgPwinOrd(:,:,1)+sum(Fagg(Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity),measureWeights(:,:,2:end),Tn),3);
                        end
                    else
                        %% Avaliação contra GT -----------------------------
                        try
                            % 1ª tentativa: orientação infinita
                            [~, imBdry] = getBoundaries(aggregated, inf);
                        catch
                            try
                                % 2ª tentativa: gera orientação baseada no gradiente
                                [~, orientim] = imgradient(aggregated);
                                orientim = round(mod(orientim, 180) / 22.5) + 1; % 8 direções
                                orientim(orientim > 8) = 8;                      % garante faixa válida
                                [~, imBdry] = getBoundaries(aggregated, orientim);
                            catch ME
                                warning('Erro ao gerar bordas para %s: %s', img_base, ME.message);
                                continue; % pula imagem se falhar de novo
                            end
                        end

                        imgBdry = logical(imBdry/255);
                        try
                            resAgg = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
                        catch ME
                            if contains(ME.message, 'The candidate image is empty')
                                warning('Imagem candidata vazia para %s. Pulando.', img_base);
                                continue;
                            else
                                rethrow(ME); % Se for outro erro, relança
                            end
                        end
                        resAgg = sortrows(resAgg,size(resAgg,2),'descend');
                        results_table = [results_table;
                            table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                                  'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
    
                        %% SALVAR mapas e bordas --------------------------
                        agg_file = fullfile(fold_aggs_cfg,sprintf('map_%s.jpg',img_base));
                        edge_file = fullfile(fold_aggs_cfg,sprintf('agg_%s.jpg',img_base));
                        if ~exist(edge_file,'file')
                            imwrite(aggregated, agg_file);
                            imwrite(imBdry, edge_file);
                        end
                        continue
                    end
                    
                    %% Avaliação contra GT -----------------------------
                        %% Avaliação contra GT -----------------------------
                        try
                            % 1ª tentativa: orientação infinita
                            [~, imBdry] = getBoundaries(aggregated, inf);
                        catch
                            disp('--- sno: inf ---')
                            try
                                % 2ª tentativa: gera orientação baseada no gradiente
                                [~, orientim] = imgradient(aggregated);
                                orientim = round(mod(orientim, 180) / 22.5) + 1; % 8 direções
                                orientim(orientim > 8) = 8;                      % garante faixa válida
                                [~, imBdry] = getBoundaries(aggregated, orientim);
                            catch ME
                                warning('Erro ao gerar bordas para %s: %s', img_base, ME.message);
                                continue; % pula imagem se falhar de novo
                            end
                        end

                        imgBdry = logical(imBdry/255);
                        try
                            resAgg = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
                        catch ME
                            if contains(ME.message, 'The candidate image is empty')
                                warning('Imagem candidata vazia para %s. Pulando.', img_base);
                                continue;
                            else
                                rethrow(ME); % Se for outro erro, relança
                            end
                        end
                        resAgg = sortrows(resAgg,size(resAgg,2),'descend');
                        results_table = [results_table;
                            table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                                  'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
    
                        %% SALVAR mapas e bordas --------------------------
                        agg_file = fullfile(fold_aggs_cfg,sprintf('map_%s.jpg',img_base));
                        edge_file = fullfile(fold_aggs_cfg,sprintf('agg_%s.jpg',img_base));
                        if ~exist(edge_file,'file')
                            imwrite(aggregated, agg_file);
                            imwrite(imBdry, edge_file);
                        end
                end % imagens
            end % T‑norm
        end % colorAgg
    end % aggFun
end % smoothing

%% SALVAR TABELAS ----------------------------------------------------------
save(fullfile(fold_tables,'results_table_full.mat'),'results_table');
save(fullfile(fold_tables,'canny_table_full.mat'),'canny_table');

%% SEGUNDA TABELA (médias/medianas por combinação) ------------------------
% Agrupar por combinação de parâmetros (sem imagem) e obter estatísticas
combVars = {'smooth','T_norm','aggFun','colorAgg'};
[G,comb] = findgroups(results_table(:,combVars));
% --- Opção A: coluna já é matriz N×3 ------------------------------------
if isnumeric(results_table.Residuals)
    resM = results_table.Residuals;              % pronto!
else
    % --- Opção B: coluna é cell de 1×3 ----------------------------------
    resM = cell2mat(results_table.Residuals);    % converte p/ matriz N×3
end
% resM assume ordem [Prec Recall F] na função ComparisonResiduals
meanStats = splitapply(@mean,resM,G);
medStats = splitapply(@median,resM,G);
comboNames = strcat(comb.smooth,'_',comb.aggFun,'_',comb.T_norm,'_',comb.colorAgg);
summary_table = table(comboNames,meanStats(:,1),meanStats(:,2),meanStats(:,3), ...
                              medStats(:,1),medStats(:,2),medStats(:,3), ...
                     'VariableNames',{'METHOD','Prec_mean','Rec_mean','F_mean','Prec_med','Rec_med','F_med'});

save(fullfile(fold_tables,'summary_table.mat'),'summary_table');

% %% ENSEMBLE ENTRE COMBINAÇÕES ---------------------------------------------
% % — Mapas já armazenados em: Aggregations/<combinação>/<imagem>/map_*.jpg
% 
% ensMethodDirs = dir(fold_aggs);
% ensMethodDirs = ensMethodDirs([ensMethodDirs.isdir] & ~startsWith({ensMethodDirs.name},'.'));
% nMethods      = numel(ensMethodDirs);
% 
% if nMethods < 2
%     warning('Ensemble: menos de 2 métodos disponíveis – etapa ignorada.');
% else
%     ensemble_table = table();
%     % pré-carrega ground-truths em memória (acelera)
%     GT = containers.Map;                 % key = img_base, value = gtImage
%     for im = 1:numel(img_files)
%         [~, b, ~] = fileparts(img_files(im).name);
%         S = load(fullfile(gt_folder,[b '.mat'])); f = fieldnames(S);
%         GT(b) = S.(f{1});
%     end
% 
%     % todos os tamanhos de pilha k = 2 … n
%     total_combinations = 0;
%     for k = 2:nMethods
%         cmbIdx = nchoosek(1:nMethods,k);
%         total_combinations = total_combinations + size(cmbIdx,1) * numel(img_files);
%     end
% 
%     % Inicializa barra de progresso
%     progress_counter = 0;
%     progress_start = tic;
% 
%     for k = 2:nMethods
%         cmbIdx = nchoosek(1:nMethods,k);       % combinações de índices
%         for c = 1:size(cmbIdx,1)
%             selDirs = ensMethodDirs(cmbIdx(c,:));
%             methodTag = strjoin({selDirs.name},' + ');
% 
%             % percorre cada imagem
%             for im = 1:numel(img_files)
%                 [~, img_base, ~] = fileparts(img_files(im).name);
%                 maps = {};
%                 allExist = true;
%                 for d = 1:k
%                     mPath = fullfile(selDirs(d).folder,selDirs(d).name,...
%                                      img_base, ['map_' img_base '.jpg']);
%                     if isfile(mPath)
%                         maps{end+1} = im2double(imread(mPath));
%                     else
%                         allExist = false; break;   % pula se faltar algum
%                     end
%                 end
%                 if ~allExist, continue; end
% 
%                 % empilha e faz MÉDIA (use max ou fuzzy se preferir)
%                 ensMap  = mean(cat(3,maps{:}),3);
% 
%                 % converte p/ borda binária
%                 [~, ensBdryImg] = getBoundaries(ensMap, inf);
%                 ensBdry = logical(ensBdryImg/255);
% 
%                 % métricas
%                 res = ComparisonResiduals('ejBCM-F', ensBdry, GT(img_base), .025);
%                 res = sortrows(res, size(res,2), 'descend');
% 
%                 ensemble_table = [ensemble_table;
%                     table({methodTag},{img_base},res(1,:), ...
%                           'VariableNames',{'METHOD','File','Residuals'})];
% 
%                 % Atualiza barra de progresso
%                 progress_counter = progress_counter + 1;
%                 elapsed_time = toc(progress_start);
%                 avg_time_per_iter = elapsed_time / progress_counter;
%                 remaining_time = (total_combinations - progress_counter) * avg_time_per_iter;
%                 percent_complete = (progress_counter / total_combinations) * 100;
% 
%                 fprintf('\r>> Progress: %d / %d (%.2f%%) | ETA: %.1fs', ...
%                         progress_counter, total_combinations, percent_complete, remaining_time);
%             end
%         end
%     end
% 
%     fprintf('\n>> Concluído em %.2fs\n', toc(progress_start));
% 
%     % —–– salva tabela detalhada
%     save(fullfile(fold_tables,'ensemble_table.mat'),'ensemble_table');
% 
%     %% Atualiza summary_table com as médias/medianas dos ensembles ----------
%     % Converte a célula para matriz N×3 diretamente
%     if iscell(ensemble_table.Residuals)
%         ensRes = vertcat(ensemble_table.Residuals{:});
%     else
%         ensRes = ensemble_table.Residuals;
%     end
%     [G2, comb2] = findgroups(ensemble_table.METHOD);
%     meanEns = splitapply(@mean,   ensRes, G2);
%     medEns  = splitapply(@median, ensRes, G2);
% 
%     ensSummary = table(comb2, meanEns(:,1), meanEns(:,2), meanEns(:,3), ...
%                               medEns(:,1),  medEns(:,2),  medEns(:,3), ...
%         'VariableNames',{'METHOD','Prec_mean','Rec_mean','F_mean', ...
%                                    'Prec_med','Rec_med','F_med'});
% 
%     % concatena ao summary_table já existente
%     summary_table = [summary_table; ensSummary]; %#ok<AGROW>
%     save(fullfile(fold_tables,'summary_table.mat'),'summary_table');
% end

