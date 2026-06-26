%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT v2-rev – Código 1 estendido com funcionalidades do Código 2
% (cache Canny ⇢ 1 arquivo por σ/smoothing/colorAgg/imagem)
% Autor: adaptado para Miqueias Amorim (2025-05-25)
% ------------------------------------------------------------------------
% • Suavização pré-Canny (none | gauss | mshift | grav) com cache .jpg
% • Estrutura de saídas granular (Canny_mat / sm / Aggregations / tables)
% • Lista completa de 21 T-normas habilitada
% • Cache dos mapas Canny por threshold, método, σ e colorAgg
% • Cache de métricas resAgg (Prec / Rec / F) em resAgg.mat
% • showProgressInfo para ETA detalhado
% • Suporte a mean-shift e gravitational mean-shift
% • Segunda tabela com estatísticas médias / medianas por combinação
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%% ENVIRONMENT SET-UP ------------------------------------------------------
clc; clearvars; close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';
addpath(KITT_COMP_MEASURES_PATH, KITT_IMP_PATH, EXTERNAL_PATH);

%% Pastas principais -------------------------------------------------------
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/UDED/dataset';%'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/';
output_root  = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/UDED/ResearchData/D_XCE_FNA';

img_folder = fullfile(dataset_root,'images/test/');
gt_folder  = fullfile(dataset_root,'ground_truth/test/');

fold_canny_mat = fullfile(output_root,'Canny_mat');
fold_sm        = fullfile(output_root,'sm');
fold_aggs      = fullfile(output_root,'Aggregations');
fold_tables    = fullfile(output_root,'tables');
cellfun(@(p) ~exist(p,'dir') && mkdir(p), ...
        {fold_canny_mat,fold_sm,fold_aggs,fold_tables});

%% Parametrização geral ----------------------------------------------------
smoothingMethods = {'none'};   % adicione mshift/grav se desejar
sigma            = 2;                  % σ do Gauss
spatialSupport   = 7; tonalSupport = 7; stopCondition = .1;
grav.iterations  = 20; grav.minDistInfFactor = .3; grav.gConst = .01;
grav.colorFactor = 3; grav.colorMetric = 'euc'; grav.posMetric = 'euc';

% T_norms = {'OmM'};%'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv',...
%            %'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC',...
%            %'FNA','FNA2','FIM','FIP'};
% 
% aggregationFunctions = {'D-XCE'};%'CT-CF','CC','D-XC','D-XCE','D-F','D-XCF1F2','D-CF1F2'};
% colorAggList         = {'mean'};%'SqSum','max','mean'};
% dissimilarity        = 'abs_diff';

T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv',...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC',...
           'FNA','FNA2','FIM','FIP'};

aggregationFunctions = {'CT-CF','CC','D-XC','D-XCE','D-F','D-XCF1F2','D-CF1F2'};
colorAggList         = {'SqSum','max','mean'};
dissimilarity        = 'abs_diff';

init_value = 1.0; f_value = 2.25; inc = 0.25;                      % thresholds
canny_table_out = true;  canny_feat_out = true;

%% Tabelas de resultados ---------------------------------------------------
results_table = table();
canny_table   = table();

%% Listagem de imagens -----------------------------------------------------
img_files = dir(fullfile(img_folder,'*.png'));%'*.jpg'

%% ETA ---------------------------------------------------------------------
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
                Tn  = T_norms{tn};  Tn1 = 'GL'; Tn2 = 'AVG';

                for im = 1:numel(img_files)
                    step_counter = step_counter + 1;
                    img_name = img_files(im).name;
                    [~,img_base,~] = fileparts(img_name);

                    [totalElapsed,stepStart] = showProgressInfo( ...
                        tn,im,Tn,img_name,Nsteps,step_counter,totalElapsed,stepStart);

                    %% Caminhos específicos ---------------------------------
                    img_path = fullfile(img_folder,img_name);
                    gt_path  = fullfile(gt_folder,[img_base '.mat']);
                    if ~isfile(gt_path), warning('GT não encontrado: %s',gt_path); continue; end

                    fold_canny_img = fullfile(fold_canny_mat,img_base);
                    if ~exist(fold_canny_img,'dir'), mkdir(fold_canny_img); end
                    fold_sm_img   = fullfile(fold_sm,img_base);
                    if ~exist(fold_sm_img,'dir'), mkdir(fold_sm_img); end
                    fold_aggs_cfg = fullfile(fold_aggs, ...
                        sprintf('%s_%s_%s_%s',aggregationFunction,Tn,colorAgg,smoothingMethod), ...
                        img_base);
                    if ~exist(fold_aggs_cfg,'dir'), mkdir(fold_aggs_cfg); end

                    agg_file = fullfile(fold_aggs_cfg,['map_' img_base '.jpg']);
                    edge_file = fullfile(fold_aggs_cfg,['agg_' img_base '.jpg']);
                    res_file  = fullfile(fold_aggs_cfg,'resAgg.mat');

                    %% Cache de métricas ------------------------------------
                    if isfile(res_file)
                        tmp = load(res_file,'resAgg'); resAgg = tmp.resAgg;
                        results_table = [results_table;
                            table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                                  'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
                        continue
                    end

                    %% Carrega/gera mapas Canny (cache por σ) ---------------
                    matrix_t = [];                                          % pilha de thresholds
                    for thr = init_value:inc:f_value
                        mat_name = sprintf('%0.2f_%s_%s_%s.mat', ...
                                            thr,smoothingMethod,colorAgg,img_base);
                        mat_path = fullfile(fold_canny_img,mat_name);

                        if canny_feat_out && isfile(mat_path)
                            load(mat_path,'imgFeat');
                        else
                            % --- Leitura & suavização (apenas 1× por crom.)
                            if thr==init_value
                                img_rgb = im2double(imread(img_path));
                                switch smoothingMethod
                                    case 'none'
                                        red_sm = img_rgb(:,:,1);
                                        green_sm = img_rgb(:,:,2);
                                        blue_sm  = img_rgb(:,:,3);
                                    case 'gauss'
                                        red_sm   = imSmoother(img_rgb(:,:,1),'gauss',sigma);
                                        green_sm = imSmoother(img_rgb(:,:,2),'gauss',sigma);
                                        blue_sm  = imSmoother(img_rgb(:,:,3),'gauss',sigma);
                                    case 'mshift'
                                        red_sm   = imSmoother(img_rgb(:,:,1)*255,'mshift',...
                                                              spatialSupport,tonalSupport,stopCondition);
                                        green_sm = imSmoother(img_rgb(:,:,2)*255,'mshift',...
                                                              spatialSupport,tonalSupport,stopCondition);
                                        blue_sm  = imSmoother(img_rgb(:,:,3)*255,'mshift',...
                                                              spatialSupport,tonalSupport,stopCondition);
                                    case 'grav'
                                        red_sm   = imSmoother(img_rgb(:,:,1),'grav',grav);
                                        green_sm = imSmoother(img_rgb(:,:,2),'grav',grav);
                                        blue_sm  = imSmoother(img_rgb(:,:,3),'grav',grav);
                                end
                            end

                            [f1,~,~] = canny(red_sm,  thr);
                            [f2,~,~] = canny(green_sm,thr);
                            [f3,~,~] = canny(blue_sm, thr);
                            switch colorAgg
                                case 'SqSum', imgFeat = sqrt(sum(cat(3,f1,f2,f3).^2,3));
                                case 'max',   imgFeat = max(cat(3,f1,f2,f3),[],3);
                                case 'mean',  imgFeat = mean(cat(3,f1,f2,f3),3);
                            end
                            imgFeat = imgFeat./(max(imgFeat(:))+eps);
                            if canny_feat_out, save(mat_path,'imgFeat'); end
                        end
                        matrix_t = cat(3,matrix_t,imgFeat);

                        % Métricas individuais Canny -----------------------
                        if canny_table_out
                            S = load(gt_path); gf = fieldnames(S); gtImg = S.(gf{1});
                            [~,cannyBin] = getBoundaries(imgFeat,inf);
                            res = ComparisonResiduals('ejBCM-F',logical(cannyBin/255),gtImg,0.025);
                            res = sortrows(res,size(res,2),'descend');
                            canny_table = [canny_table;
                                table({smoothingMethod},{thr},{Tn},{aggregationFunction}, ...
                                      {colorAgg},{img_base},res(1,:), ...
                                      'VariableNames',{'smooth','thr','T_norm','aggFun', ...
                                      'colorAgg','File','Residuals'})];
                        end
                    end % thresholds

                    %% Usa mapa fuzzy pronto se existir --------------------
                    aggregated = []; imBdry = [];
                    if isfile(agg_file), aggregated = im2double(imread(agg_file)); end
                    if isfile(edge_file), imBdry    = imread(edge_file);          end

                    if isempty(aggregated)
                        %% INTEGRAL / AGREGAÇÃO -----------------------------
                        N = size(matrix_t,3); if N<2, warning('N<2 – %s',img_base); continue; end
                        imgPwinOrd = sort(matrix_t,3,'ascend');
                        measureWeights = permute(powerMeasure(N,0.5),[1 3 2]);

                        switch aggregationFunction
                            case 'CT-CF'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Fagg(imgPwinOrd(:,:,2:N)-imgPwinOrd(:,:,1:N-1), ...
                                             measureWeights(:,:,2:end),Tn),3);
                            case 'CC'
                                aggregated = min(1,imgPwinOrd(:,:,1) + ...
                                    sum(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn) - ...
                                        Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3));
                            case 'D-XC'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Fagg(Diss(0,measureWeights(:,:,2:end),dissimilarity), ...
                                             Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity),Tn),3);
                            case 'D-XCE'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Diss(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn), ...
                                             Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn),dissimilarity),3);
                            case 'D-F'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Fagg(Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity), ...
                                             measureWeights(:,:,2:end),Tn),3);
                            case 'D-XCF1F2'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Diss(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn1), ...
                                             Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn2),dissimilarity),3);
                            case 'D-CF1F2'
                                aggregated = imgPwinOrd(:,:,1) + ...
                                    sum(Fagg(Diss(imgPwinOrd(:,:,2:N),imgPwinOrd(:,:,1:N-1),dissimilarity), ...
                                             measureWeights(:,:,2:end),Tn),3);
                        end
                        imwrite(aggregated,agg_file);
                    end

                    %% Borda ------------------------------------------------
                    if isempty(imBdry)
                        [~,imBdry] = getBoundaries(aggregated,inf);
                        imwrite(imBdry,edge_file);
                    end

                    %% Avaliação -------------------------------------------
                    S = load(gt_path); gf = fieldnames(S); gtImg = S.(gf{1});
                    imgBdry = logical(imBdry/255);
                    resAgg = ComparisonResiduals('ejBCM-F',imgBdry,gtImg,0.025);
                    resAgg = sortrows(resAgg,size(resAgg,2),'descend');

                    save(res_file,'resAgg');

                    results_table = [results_table;
                        table({smoothingMethod},{Tn},{aggregationFunction},{colorAgg},{img_base},resAgg(1,:), ...
                              'VariableNames',{'smooth','T_norm','aggFun','colorAgg','File','Residuals'})];
                end % imagens
            end % T-norm
        end % colorAgg
    end % aggregationFunction
end % smoothing

%% SALVAR TABELAS ----------------------------------------------------------
save(fullfile(fold_tables,'results_table_full.mat'),'results_table','-v7.3');
save(fullfile(fold_tables,'canny_table_full.mat'),'canny_table','-v7.3');

%% SEGUNDA TABELA (médias/medianas) ---------------------------------------
combVars = {'smooth','T_norm','aggFun','colorAgg'};
[G,comb] = findgroups(results_table(:,combVars));
resM = results_table.Residuals;%resM     = cell2mat(results_table.Residuals);
meanStats = splitapply(@mean,   resM,G);
medStats  = splitapply(@median, resM,G);
comboNames = strcat(comb.smooth,'_',comb.aggFun,'_',comb.T_norm,'_',comb.colorAgg);
summary_table = table(comboNames,meanStats(:,1),meanStats(:,2),meanStats(:,3), ...
                              medStats(:,1),medStats(:,2),medStats(:,3), ...
                      'VariableNames',{'METHOD','Prec_mean','Rec_mean','F_mean', ...
                                       'Prec_med','Rec_med','F_med'});
save(fullfile(fold_tables,'summary_table.mat'),'summary_table','-v7.3');
