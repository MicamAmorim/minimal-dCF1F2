
%% ENVIRONMENT SET-UP ------------------------------------------------------
clc; clearvars; close all;

% 1) Caminhos para funções auxiliares que você usa em vários scripts
KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';

addpath(KITT_COMP_MEASURES_PATH, ...
        KITT_IMP_PATH, ...
        EXTERNAL_PATH);

% (caso trabalhe com Parallel Toolbox, inicie o pool aqui se quiser)
% parpool("local");

%% Pastas principais -------------------------------------------------------
% 2) Raiz do conjunto de dados (imagens + ground truth)
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/';

% 3) Raiz onde todos os resultados serão gravados
output_root  = 'D:/EdgeDetection_Agg/Ensemble-Cross-Agg/ResearchData/Granular';

% --- Subpastas fixas dentro do dataset -----------------------------------
img_folder = fullfile(dataset_root,'images','test');        % imagens de entrada
gt_folder  = fullfile(dataset_root,'ground_truth','test');  % GT salvos em .mat

%% LISTA DE IMAGENS --------------------------------------------------------
% cria apenas se ainda não existir (útil quando roda o ensemble isolado)
if ~exist('img_files','var') || isempty(img_files)
    img_files = dir(fullfile(img_folder,'*.jpg'));   % ajuste extensão se precisar
end

% --- Subpastas de saída para a etapa *single-method* ---------------------
fold_canny_mat = fullfile(output_root,'Canny_mat');   % cache dos mapas Canny
fold_sm        = fullfile(output_root,'sm');          % cache de imagens suavizadas
fold_aggs      = fullfile(output_root,'Aggregations');% mapas agregados de cada método
fold_tables    = fullfile(output_root,'tables');      % resultados (MAT/tabelas)

% --- Subpasta de saída para os ENSEMBLES ---------------------------------
fold_ensembles = fullfile(output_root,'Ensembles');   % mapas agregados dos ensembles

% Cria qualquer pasta que ainda não exista
cellfun(@(p) ~exist(p,'dir') && mkdir(p), ...
        {fold_canny_mat, fold_sm, fold_aggs, fold_tables, fold_ensembles});


%% ========== CONFIGURAÇÃO DO ENSEMBLE AGGREGATION ========================
% Escolha UMA opção em ensembleAggFun (tem de existir nos seus utilitários)
ensembleAggFun = 'CT-CF';     % {'CT-CF','CC','D-XC','D-XCE','D-F','D-XCF1F2','D-CF1F2'}

% T-normas a empregar (mesma convenção que já usa no pipeline)
ensembleTn  = 'min';          % t-norm principal (prod, min, lukasiewicz, …)
ensembleTn1 = 'GL';           % só para D-XCF1F2  (1.ª CF)
ensembleTn2 = 'AVG';          % só para D-XCF1F2  (2.ª CF)

% Função de dissimilaridade (é a mesma que usa no passo original)
dissimilarity = 'abs_diff';


%% === ENSEMBLE (apenas TOP-10) ============================================
% Crie a lista manualmente OU derive do summary_table
top10 = { ...
    'D-XCE_FNA_SqSum_none', ...
    'CC_RS_max_none', ...
    'D-XCF1F2_FIP_max_none', ...
    'D-XCF1F2_GM_SqSum_none', ...
    'D-F_CF_mean_none', ...
    'D-F_CL_max_none', ...
    'D-F_min_SqSum_none', ...
    'CC_AVG_SqSum_none', ...
    'CC_OmM_SqSum_none', ...
    'D-XCE_OmM_mean_none'};

top3 = { ...
    'D-XCE_FNA_SqSum_none', ...
    'CC_RS_max_none', ...
    'D-XCF1F2_FIP_max_none'};

fold_ensembles = fullfile(output_root,'Ensembles');
if ~exist(fold_ensembles,'dir'), mkdir(fold_ensembles); end

% Filtra só as pastas desejadas
allDirs = dir(fold_aggs);
allDirs = allDirs([allDirs.isdir] & ~startsWith({allDirs.name},'.'));
selDirs = allDirs(ismember({allDirs.name}, top3));%top10
nSel    = numel(selDirs);

if nSel < 2
    warning('Ensemble: menos de 2 métodos TOP disponíveis – etapa ignorada.');
else
    fprintf('\n=== Ensemble com %d métodos TOP ===\n', nSel);

    %% --- Pré-carrega GT para acelerar
    GT = containers.Map;
    for im = 1:numel(img_files)
        [~, b, ~] = fileparts(img_files(im).name);
        S = load(fullfile(gt_folder,[b '.mat'])); f = fieldnames(S);
        GT(b) = S.(f{1});
    end

    ensemble_table = struct([]); row = 0;                 % pré-alocar via struct
    %% —— ETA simples
    totalComb = 0;
    for k = 2:nSel, totalComb = totalComb + nchoosek(nSel,k)*numel(img_files); end
    t0 = tic; prog = 0;

    %% === LOOP PRINCIPAL ==================================================
    for k = 2:nSel
        cmbIdx = nchoosek(1:nSel,k);
        for c = 1:size(cmbIdx,1)
            cmbDirs = selDirs(cmbIdx(c,:));
            methodTag = strjoin({cmbDirs.name},' + ');

            for im = 1:numel(img_files)
                [~, img_base, ~] = fileparts(img_files(im).name);

                %% Lê mapas ------------------------------------------------
                stack = {};
                ok = true;
                for d = 1:k
                    mPath = fullfile(cmbDirs(d).folder, cmbDirs(d).name, ...
                                     img_base, ['map_' img_base '.jpg']);
                    if isfile(mPath)
                        stack{end+1} = im2double(imread(mPath));
                    else
                        ok = false; break
                    end
                end
                if ~ok, continue, end

                %% AGREGAÇÃO SELECIONÁVEL --------------------------------
                maps   = cat(3, stack{:});
                N      = size(maps,3);
                pwin   = sort(maps,3,'ascend');
                w      = permute(powerMeasure(N,0.5), [1 3 2]);   % pesos CF

                switch ensembleAggFun
                    case 'CT-CF'       % 1 t-norm
                        ensMap = pwin(:,:,1) + ...
                                 sum(Fagg(pwin(:,:,2:N)-pwin(:,:,1:N-1), ...
                                          w(:,:,2:N), ensembleTn), 3);

                    case 'CC'          % 1 t-norm
                        ensMap = min(1, pwin(:,:,1) + ...
                                 sum(Fagg(pwin(:,:,2:N), w(:,:,2:N), ensembleTn) - ...
                                     Fagg(pwin(:,:,1:N-1), w(:,:,2:N), ensembleTn), 3));

                    case 'D-XC'        % 1 t-norm + dissimilaridade
                        ensMap = pwin(:,:,1) + ...
                                 sum(Fagg(Diss(0,w(:,:,2:N),dissimilarity), ...
                                          Diss(pwin(:,:,2:N),pwin(:,:,1:N-1),dissimilarity), ...
                                          ensembleTn), 3);

                    case 'D-XCE'       % 1 t-norm + dissimilaridade
                        ensMap = pwin(:,:,1) + ...
                                 sum(Diss(Fagg(pwin(:,:,2:N), w(:,:,2:N), ensembleTn), ...
                                          Fagg(pwin(:,:,1:N-1),w(:,:,2:N), ensembleTn), ...
                                          dissimilarity), 3);

                    case 'D-F'         % 1 t-norm + dissimilaridade
                        ensMap = pwin(:,:,1) + ...
                                 sum(Fagg(Diss(pwin(:,:,2:N),pwin(:,:,1:N-1),dissimilarity), ...
                                          w(:,:,2:N), ensembleTn), 3);

                    case 'D-XCF1F2'    % 3 t-normas (Tn1, Tn2, Tn)
                        ensMap = pwin(:,:,1) + ...
                                 sum(Diss(Fagg(pwin(:,:,2:N), w(:,:,2:N), ensembleTn1), ...
                                          Fagg(pwin(:,:,1:N-1),w(:,:,2:N), ensembleTn2), ...
                                          dissimilarity), 3);

                    case 'D-CF1F2'     % 1 t-norm + dissimilaridade
                        ensMap = pwin(:,:,1) + ...
                                 sum(Fagg(Diss(pwin(:,:,2:N),pwin(:,:,1:N-1),dissimilarity), ...
                                          w(:,:,2:N), ensembleTn), 3);

                    otherwise
                        error('Função de agregação "%s" não reconhecida.', ensembleAggFun);
                end

                ensMap = min(1,max(0,ensMap));   % clamp para [0,1]


                %% Extrai bordas e métrica --------------------------------
                [~, ensBdryImg] = getBoundaries(ensMap, inf);
                ensBdry = logical(ensBdryImg/255);
                res     = ComparisonResiduals('ejBCM-F', ensBdry, GT(img_base), .025);
                res     = sortrows(res, size(res,2), 'descend');

                %% Salva imagem -------------------------------------------
                outDir = fullfile(fold_ensembles, methodTag, img_base);
                if ~exist(outDir,'dir'), mkdir(outDir); end
                imwrite(ensMap, fullfile(outDir, ['ens_' img_base '.jpg']));

                %% Acumula na tabela --------------------------------------
                row = row + 1;
                ensemble_table(row).METHOD    = {methodTag};   %#ok<SAGROW>
                ensemble_table(row).File      = {img_base};
                ensemble_table(row).Residuals = res(1,:);

                %% ETA ----------------------------------------------------
                prog = prog + 1;
                fprintf('\rEnsemble %d / %d | ETA %.1fs', ...
                        prog, totalComb, (toc(t0)/prog)*(totalComb-prog));
            end
        end
    end
    fprintf('\n>> Ensembles concluídos em %.1fs\n', toc(t0));

    %% === SUMÁRIO FINAL ===================================================
    ensemble_table = struct2table(ensemble_table);
    if iscell(ensemble_table.Residuals)
        ensRes = vertcat(ensemble_table.Residuals{:});
    else
        ensRes = ensemble_table.Residuals;
    end
    [G, comb] = findgroups(ensemble_table.METHOD);
    meanEns = splitapply(@(x)mean(x,1), ensRes, G);
    medEns  = splitapply(@(x)median(x,1),ensRes, G);

    summary_ensemble_table = table(comb, meanEns(:,1), meanEns(:,2), meanEns(:,3), ...
                                         medEns(:,1),  medEns(:,2),  medEns(:,3), ...
        'VariableNames',{'METHOD','Prec_mean','Rec_mean','F_mean', ...
                                   'Prec_med','Rec_med','F_med'});

    save(fullfile(output_root,'tables','summary_ensemble_table.mat'), ...
         'summary_ensemble_table');
end
