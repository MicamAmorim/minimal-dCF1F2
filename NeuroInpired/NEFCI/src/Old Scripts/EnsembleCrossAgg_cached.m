%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT v2 – Código 1 estendido com funcionalidades do Código 2
% (versão com cache de resAgg.mat por combinação + imagem)
% Autor: adaptado para Miqueias Amorim (2025‑05‑22)
% ------------------------------------------------------------------------
% • Suavização pré‑Canny (opções: none | gauss | mshift | grav) com cache .jpg
% • Estrutura de saídas granular (Canny mat / sm / Aggregations / tables)
% • Lista completa de 21 T‑normas habilitada
% • Cache de mapas Canny: limiar, método de suavização, T‑norma, função, colorAgg
% • NEW ► Cache de métricas resAgg (Prec / Rec / F) em resAgg.mat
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
smoothingMethods   = {'none'};%,'gauss','mshift','grav'};
sigma              = 2;                                     % gauss σ
spatialSupport     = 7; tonalSupport = 7; stopCondition = .1; % mean‑shift
% gravitational parameters
grav.iterations = 20; grav.minDistInfFactor = 0.3; grav.gConst = 0.01;
grav.colorFactor = 3; grav.colorMetric = 'euc'; grav.posMetric = 'euc';

T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv',...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC',...
           'FNA','FNA2','FIM','FIP'};

aggregationFunctions = {'CT-CF','CC','D-XC','D-XCE','D-F','D-XCF1F2','D-CF1F2'};
colorAggList = {'SqSum','max','mean'};
dissimilarity = 'abs_diff';

% Canny thresholds (high/low ratio interno da função canny)
init_value = 1.0; f_value = 2.25; inc = 0.25;              % 1:0.25:2.25

canny_table_out = true;  canny_feat_out = true;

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
                Tn  = T_norms{tn};
                Tn1 = 'GL'; Tn2 = 'AVG';   % pares fixos para D-XCF1F2 / D-CF1F2

                for im = 1:numel(img_files)
                    step_counter = step_counter + 1;
                    img_name = img_files(im).name;
                    [totalElapsed, stepStart] = showProgressInfo( ...
                        tn, im, Tn, img_name, Nsteps, step_counter, totalElapsed, stepStart);

                    %% Caminhos específicos da imagem -------------------
                    [~, img_base, ~] = fileparts(img_name);

                    img_path = fullfile(img_folder, img_name);
                    gt_path  = fullfile(gt_folder, [img_base '.mat']);
                    if ~isfile(gt_path), warning('GT não encontrado: %s', gt_path); continue; end

                    % Sub‑pastas dedicadas
                    fold_canny_img = fullfile(fold_canny_mat, img_base); if ~exist(fold_canny_img,'dir'), mkdir(fold_canny_img); end
                    fold_sm_img   = fullfile(fold_sm, img_base);        if ~exist(fold_sm_img,'dir'), mkdir(fold_sm_img); end
                    fold_aggs_cfg = fullfile(fold_aggs, sprintf('%s_%s_%s_%s', ...
                                         aggregationFunction, Tn, colorAgg, smoothingMethod), img_base);
                    if ~exist(fold_aggs_cfg,'dir'), mkdir(fold_aggs_cfg); end

                    agg_file  = fullfile(fold_aggs_cfg, ['map_' img_base '.jpg']);  % mapa fuzzy
                    edge_file = fullfile(fold_aggs_cfg, ['agg_' img_base '.jpg']);  % borda
                    res_file  = fullfile(fold_aggs_cfg, 'resAgg.mat');              % ► novo cache de métricas

                    %% 1) Se já existe resAgg.mat → carrega, preenche e continue
                    if isfile(res_file)
                        tmp = load(res_file,'resAgg'); resAgg = tmp.resAgg;
                        disp('--- res:table ---')
                        results_table = [results_table;
                            table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                                  'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
                        continue  % próximo img
                    end

                    %% 2) Se mapas existem, carrega; senão, calcularemos abaixo
                    aggregated = []; imBdry = [];
                    if isfile(agg_file),  aggregated = im2double(imread(agg_file)); end
                    if isfile(edge_file), imBdry    = imread(edge_file);          end

                    %% 3) Se ainda não há mapa fuzzy, executar pipeline completo
                    if isempty(aggregated)
                        %% Ground‑truth (necessário se formos calcular Canny depois)
                        S = load(gt_path); gf = fieldnames(S); gtImage = S.(gf{1});

                        %% Leitura + suavização (apenas 1x por imagem) -----
                        img_rgb = im2double(imread(img_path));
                        switch smoothingMethod
                            case 'none'
                                red_sm   = img_rgb(:,:,1); green_sm = img_rgb(:,:,2); blue_sm  = img_rgb(:,:,3);
                            case 'gauss'
                                red_sm   = imSmoother(img_rgb(:,:,1),'gauss',sigma);
                                green_sm = imSmoother(img_rgb(:,:,2),'gauss',sigma);
                                blue_sm  = imSmoother(img_rgb(:,:,3),'gauss',sigma);
                            case 'mshift'
                                red_sm   = imSmoother(img_rgb(:,:,1)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                                green_sm = imSmoother(img_rgb(:,:,2)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                                blue_sm  = imSmoother(img_rgb(:,:,3)*255,'mshift',spatialSupport,tonalSupport,stopCondition);
                            case 'grav'
                                red_sm   = imSmoother(img_rgb(:,:,1),'grav',grav);
                                green_sm = imSmoother(img_rgb(:,:,2),'grav',grav);
                                blue_sm  = imSmoother(img_rgb(:,:,3),'grav',grav);
                        end
                        % salva suavizados (cache) --------------------------------
                        if ~strcmp(smoothingMethod,'none')
                            sm_tag = sprintf('sm-%s', smoothingMethod);
                            if strcmp(smoothingMethod,'gauss'), sm_tag = sprintf('%s-%.1f', sm_tag, sigma); end
                            red_file = fullfile(fold_sm_img, [sm_tag '-red.jpg']);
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
                                imgFeat = imgFeat / (max(imgFeat(:))+eps);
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
                        measureWeights = powerMeasure(N,0.5);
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
                        imwrite(aggregated, agg_file);  % salva mapa fuzzy recém‑calculado
                    end % fim do cálculo de aggregated

                    %% 4) Geração da borda se não existir ------------------
                    if isempty(imBdry)
                        try
                            [~, imBdry] = getBoundaries(aggregated, inf);
                        catch
                            disp('--- sno: inf ---')
                            try
                                [~, orientim] = imgradient(aggregated);
                                orientim = round(mod(orientim, 180) / 22.5) + 1;
                                orientim(orientim > 8) = 8;
                                [~, imBdry] = getBoundaries(aggregated, orientim);
                            catch ME
                                warning('Erro ao gerar bordas para %s: %s', img_base, ME.message);
                                continue;
                            end
                        end
                        imwrite(imBdry, edge_file);
                    end

                    %% 5) Avaliação contra GT + salvamento do cache --------
                    %if ~exist('gtImage','var')  % pode não ter sido carregado se aggregated existia
                    S = load(gt_path); gf = fieldnames(S); gtImage = S.(gf{1});
                    %end
                    imgBdry = logical(imBdry/255);
                    try
                        resAgg = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
                    catch ME
                        if contains(ME.message, 'The candidate image is empty')
                            warning('Imagem candidata vazia para %s. Pulando.', img_base);
                            continue;
                        else
                            rethrow(ME);
                        end
                    end
                    resAgg = sortrows(resAgg,size(resAgg,2),'descend');

                    save(res_file,'resAgg');  % ► cache final

                    results_table = [results_table;
                        table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                              'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
                end % imagens
            end % T-norm
        end % colorAgg
    end % aggFun
end % smoothing

%% SALVAR TABELAS ----------------------------------------------------------
save(fullfile(fold_tables,'results_table_full.mat'),'results_table');
save(fullfile(fold_tables,'canny_table_full.mat'),'canny_table');

%% SEGUNDA TABELA (médias/medianas por combinação) ------------------------
combVars = {'smooth','T_norm','aggFun','colorAgg'};
[G,comb] = findgroups(results_table(:,combVars));
if isnumeric(results_table.Residuals)
    resM = results_table.Residuals;
else
    resM = cell2mat(results_table.Residuals);
end
meanStats = splitapply(@mean,resM,G);
medStats  = splitapply(@median,resM,G);
comboNames = strcat(comb.smooth,'_',comb.aggFun,'_',comb.T_norm,'_',comb.colorAgg);
summary_table = table(comboNames,meanStats(:,1),meanStats(:,2),meanStats(:,3), ...
                              medStats(:,1),medStats(:,2),medStats(:,3), ...
                     'VariableNames',{'METHOD','Prec_mean','Rec_mean','F_mean','Prec_med','Rec_med','F_med'});

save(fullfile(fold_tables,'summary_table.mat'),'summary_table');
