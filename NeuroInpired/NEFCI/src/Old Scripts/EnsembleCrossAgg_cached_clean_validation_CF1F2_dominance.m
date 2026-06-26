%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT PARALELO — D-XCF1F2
% Pipeline IDÊNTICO ao Código 1 (Granular), só difere em:
%   • processamento paralelo (parfor)
%   • única função de agregação: D-XCF1F2
%   • dominância F1 >= F2
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clc; clearvars; close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';
addpath(KITT_COMP_MEASURES_PATH, KITT_IMP_PATH, EXTERNAL_PATH);

%% POOL --------------------------------------------------------------------
p = gcp('nocreate');
if ~isempty(p), delete(p); end
parpool('local');

%% PATHS -------------------------------------------------------------------
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/';
output_root  = 'D:/EdgeDetection_Agg/Ensemble-Cross-Agg/ResearchData/CF1F2_dominance';

img_folder     = fullfile(dataset_root, 'images/test/');
gt_folder      = fullfile(dataset_root, 'ground_truth/test/');
fold_canny_mat = fullfile(output_root,  'Canny_mat');
fold_sm        = fullfile(output_root,  'sm');
fold_aggs      = fullfile(output_root,  'Aggregations');
fold_tables    = fullfile(output_root,  'tables');

if ~exist(fold_canny_mat,'dir'), mkdir(fold_canny_mat); end
if ~exist(fold_sm,'dir'),        mkdir(fold_sm);        end
if ~exist(fold_aggs,'dir'),      mkdir(fold_aggs);      end
if ~exist(fold_tables,'dir'),    mkdir(fold_tables);    end

%% PARAMS ------------------------------------------------------------------
smoothingMethods     = {'none'};
sigma                = 2;
spatialSupport       = 7; tonalSupport = 7; stopCondition = .1;
grav.iterations      = 20; grav.minDistInfFactor = .3; grav.gConst = .01;
grav.colorFactor     = 3; grav.colorMetric = 'euc'; grav.posMetric = 'euc';

T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv', ...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC', ...
           'FNA','FNA2','FIM','FIP'};

aggregationFunctions = {'D-XCF1F2'};
colorAggList         = {'SqSum','max','mean'};
dissimilarityList    = {'abs_diff'};

init_value = 1.0; f_value = 2.25; inc = 0.25;
canny_feat_out     = true;
save_smoothed_imgs = true;

img_files  = dir(fullfile(img_folder,'*.jpg'));
thr_values = init_value:inc:f_value;
n_thr      = numel(thr_values);

%% =========================================================================
% FILTRO DE T-NORMAS — comente a linha abaixo para rodar todos os pares
% =========================================================================
filter_Tn1 = 'FNA';   filter_Tn2 = 'FNA';
% filter_Tn1 = '';    filter_Tn2 = '';      % descomente para rodar tudo

%% MATRIZ DE DOMINÂNCIA ----------------------------------------------------
name2idx      = containers.Map(T_norms, num2cell(1:numel(T_norms)));
validPairMask = false(numel(T_norms), numel(T_norms));

dominanceMap = {
    'prod',        {'prod','lukasiewicz','DP','OmM','FBPC'};
    'min',         {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','CF','CL','FBPC','FNA'};
    'lukasiewicz', {'lukasiewicz','DP'};
    'DP',          {'DP'};
    'hamacher',    {'prod','lukasiewicz','DP','hamacher','OmM','CF','FBPC'};
    'OB',          {'prod','lukasiewicz','DP','OB','OmM','FBPC'};
    'OmM',         {'DP','OmM','FBPC'};
    'ODiv',        {'prod','lukasiewicz','DP','OB','OmM','ODiv','FBPC'};
    'GM',          {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','GM','HM','RS','CF','CL','FBPC','FNA'};
    'HM',          {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','HM','CF','CL','FBPC','FNA'};
    'sine',        {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','GM','HM','sine','RS','CF','CL','AVG','GL','FBPC','FNA','FNA2','FIM','FIP'};
    'CF',          {'prod','lukasiewicz','DP','OmM','CF','FBPC'};
    'CL',          {'lukasiewicz','DP','CL','FBPC'};
    'AVG',         {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','GM','HM','RS','CF','CL','AVG','FBPC','FNA','FNA2'};
    'RS',          {'prod','lukasiewicz','DP','OB','OmM','RS','FBPC'};
    'GL',          {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','GM','HM','RS','CF','CL','GL','FBPC','FNA'};
    'FBPC',        {'DP','FBPC'};
    'FNA',         {'DP','FNA'};
    'FNA2',        {'DP','FNA','FNA2'};
    'FIM',         {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','CF','CL','FBPC','FNA','FIM'};
    'FIP',         {'prod','min','lukasiewicz','DP','hamacher','OB','OmM','ODiv','CF','CL','FBPC','FNA','FIM','FIP'};
};

for r = 1:size(dominanceMap,1)
    i     = name2idx(dominanceMap{r,1});
    j_idx = cell2mat(values(name2idx, dominanceMap{r,2}));
    validPairMask(i, j_idx) = true;
end

% Aplicar filtro de T-normas na máscara
if ~isempty(filter_Tn1)
    maskFilter = false(numel(T_norms), numel(T_norms));
    maskFilter(name2idx(filter_Tn1), name2idx(filter_Tn2)) = true;
    validPairMask = validPairMask & maskFilter;
end

fprintf('Pares válidos a processar: %d\n', nnz(validPairMask));

%% ETA e log de erros ------------------------------------------------------
total_imgs = numel(img_files);
start_time = tic;
dq_eta     = parallel.pool.DataQueue;
afterEach(dq_eta, @(~) printETA(start_time, total_imgs));

error_file = fullfile(output_root, 'erros.txt');
if isfile(error_file), delete(error_file); end
dq_error = parallel.pool.DataQueue;
afterEach(dq_error, @(msg) logErrorToFile(error_file, msg));

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FASE 1 — CACHE CANNY EM PARALELO
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp('FASE 1 - cache Canny');

for im = 1:numel(img_files)
    [~, img_base_pre, ~] = fileparts(img_files(im).name);
    d1 = fullfile(fold_canny_mat, img_base_pre);
    d2 = fullfile(fold_sm,        img_base_pre);
    if ~isfolder(d1), mkdir(d1); end
    if ~isfolder(d2), mkdir(d2); end
end

sm_methods_par     = smoothingMethods;
colorAggList_par   = colorAggList;
thr_values_par     = thr_values;
n_thr_par          = n_thr;
img_folder_par     = img_folder;
fold_canny_mat_par = fold_canny_mat;
fold_sm_par        = fold_sm;
sigma_par          = sigma;
spatialSupport_par = spatialSupport;
tonalSupport_par   = tonalSupport;
stopCondition_par  = stopCondition;
grav_par           = grav;
save_sm_par        = save_smoothed_imgs;
canny_feat_par     = canny_feat_out;

parfor im = 1:numel(img_files)
    img_name = img_files(im).name;
    [~, img_base, ~] = fileparts(img_name);
    img_path = fullfile(img_folder_par, img_name);

    fold_canny_img = fullfile(fold_canny_mat_par, img_base);
    fold_sm_img    = fullfile(fold_sm_par,        img_base);

    img_rgb = im2double(imread(img_path));

    for sm = 1:numel(sm_methods_par)
        smoothingMethod = sm_methods_par{sm};

        switch smoothingMethod
            case 'none'
                red_sm   = img_rgb(:,:,1);
                green_sm = img_rgb(:,:,2);
                blue_sm  = img_rgb(:,:,3);
            case 'gauss'
                red_sm   = imSmoother(img_rgb(:,:,1), 'gauss', sigma_par);
                green_sm = imSmoother(img_rgb(:,:,2), 'gauss', sigma_par);
                blue_sm  = imSmoother(img_rgb(:,:,3), 'gauss', sigma_par);
            case 'mshift'
                red_sm   = imSmoother(img_rgb(:,:,1)*255, 'mshift', spatialSupport_par, tonalSupport_par, stopCondition_par);
                green_sm = imSmoother(img_rgb(:,:,2)*255, 'mshift', spatialSupport_par, tonalSupport_par, stopCondition_par);
                blue_sm  = imSmoother(img_rgb(:,:,3)*255, 'mshift', spatialSupport_par, tonalSupport_par, stopCondition_par);
            case 'grav'
                red_sm   = imSmoother(img_rgb(:,:,1), 'grav', grav_par);
                green_sm = imSmoother(img_rgb(:,:,2), 'grav', grav_par);
                blue_sm  = imSmoother(img_rgb(:,:,3), 'grav', grav_par);
        end

        if save_sm_par
            sm_file = fullfile(fold_sm_img, sprintf('%s_%s.jpg', smoothingMethod, img_base));
            if ~isfile(sm_file)
                sm_rgb = cat(3, red_sm, green_sm, blue_sm);
                sm_rgb = sm_rgb ./ (max(sm_rgb(:)) + eps);
                imwrite(sm_rgb, sm_file);
            end
        end

        for ca = 1:numel(colorAggList_par)
            colorAgg = colorAggList_par{ca};

            for ti = 1:n_thr_par
                thr      = thr_values_par(ti);
                mat_name = sprintf('%0.2f_%s_%s_%s.mat', thr, smoothingMethod, colorAgg, img_base);
                mat_path = fullfile(fold_canny_img, mat_name);

                if isfile(mat_path), continue; end

                [f1,~,~] = canny(red_sm,   thr);
                [f2,~,~] = canny(green_sm, thr);
                [f3,~,~] = canny(blue_sm,  thr);

                switch colorAgg
                    case 'SqSum', imgFeat = sqrt(sum(cat(3,f1,f2,f3).^2, 3));
                    case 'max',   imgFeat = max(cat(3,f1,f2,f3), [], 3);
                    case 'mean',  imgFeat = mean(cat(3,f1,f2,f3), 3);
                end

                imgFeat = imgFeat ./ (max(imgFeat(:)) + eps);
                if canny_feat_par, save(mat_path, 'imgFeat'); end %#ok<PFBNS>
            end
        end
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FASE 2 — AGREGAÇÃO
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp('FASE 2 - agregações');

% Pré-criar pastas
for sm = 1:numel(smoothingMethods)
    for agg = 1:numel(aggregationFunctions)
        for ca = 1:numel(colorAggList)
            for tn1 = 1:numel(T_norms)
                for tn2 = 1:numel(T_norms)
                    if ~validPairMask(tn1, tn2), continue; end
                    for dss = 1:numel(dissimilarityList)
                        fold_cfg_root = fullfile(fold_aggs, ...
                            sprintf('%s_%s_%s_%s_%s_%s', aggregationFunctions{agg}, ...
                            T_norms{tn1}, T_norms{tn2}, colorAggList{ca}, ...
                            smoothingMethods{sm}, dissimilarityList{dss}));
                        if ~isfolder(fold_cfg_root), mkdir(fold_cfg_root); end
                        for k = 1:numel(img_files)
                            [~, img_base_pre, ~] = fileparts(img_files(k).name);
                            d = fullfile(fold_cfg_root, img_base_pre);
                            if ~isfolder(d), mkdir(d); end
                        end
                    end
                end
            end
        end
    end
end

results_cell_all = cell(numel(img_files), 1);
for im = 1:numel(img_files)
    results_cell_all{im} = {};
end

parfor im = 1:numel(img_files)
    [~, img_base, ~] = fileparts(img_files(im).name);
    gt_path = fullfile(gt_folder, [img_base '.mat']);

    if ~isfile(gt_path)
        results_cell_all{im} = {}; %#ok<PFBNS>
        send(dq_eta, []);
        continue;
    end

    

    local_results = {};

    for sm = 1:numel(smoothingMethods)
        sm_par         = smoothingMethods{sm};
        fold_canny_img = fullfile(fold_canny_mat, img_base);

        for ca = 1:numel(colorAggList)
            ca_par   = colorAggList{ca};

            % --- Montagem da pilha (idêntica ao Código 1) -----------------
            matrix_t = [];
            for ti = 1:n_thr
                thr      = thr_values(ti);
                mat_name = sprintf('%0.2f_%s_%s_%s.mat', thr, sm_par, ca_par, img_base);
                mat_path = fullfile(fold_canny_img, mat_name);
                tmpFeat  = load(mat_path, 'imgFeat');
                matrix_t = cat(3, matrix_t, tmpFeat.imgFeat);   % igual ao Código 1
            end

            N = size(matrix_t, 3);
            if N < 2, continue; end

            imgPwinOrd     = sort(matrix_t, 3, 'ascend');
            measureWeights = permute(powerMeasure(N, 0.5), [1 3 2]);

            for agg = 1:numel(aggregationFunctions)
                agg_par = aggregationFunctions{agg};

                for tn1 = 1:numel(T_norms)
                    Tn1_par = T_norms{tn1};

                    for tn2 = 1:numel(T_norms)
                        if ~validPairMask(tn1, tn2), continue; end
                        Tn2_par = T_norms{tn2};

                        for dss = 1:numel(dissimilarityList)
                            diss_par = dissimilarityList{dss};

                            fold_cfg_root = fullfile(fold_aggs, ...
                                sprintf('%s_%s_%s_%s_%s_%s', agg_par, Tn1_par, Tn2_par, ca_par, sm_par, diss_par));
                            d = fullfile(fold_cfg_root, img_base);

                            res_file  = fullfile(d, 'resAgg.mat');
                            agg_file  = fullfile(d, ['map_' img_base '.jpg']);
                            edge_file = fullfile(d, ['agg_' img_base '.jpg']);

                            try
                                %% Cache de métricas — igual ao Código 1
                                if isfile(res_file)
                                    tmp    = load(res_file, 'resAgg');
                                    resAgg = tmp.resAgg;

                                else
                                    %% Cache parcial do mapa — igual ao Código 1
                                    aggregated = [];
                                    imBdry     = [];
                                    if isfile(agg_file)
                                        aggregated = im2double(imread(agg_file));
                                    end
                                    if isfile(edge_file)
                                        imBdry = imread(edge_file);
                                    end

                                    %% Agregação — só se mapa não existir
                                    if isempty(aggregated)
                                        aggregated = imgPwinOrd(:,:,1) + ...
                                            sum(Diss(Fagg(imgPwinOrd(:,:,2:N),measureWeights(:,:,2:end),Tn1_par), ...
                                                     Fagg(imgPwinOrd(:,:,1:N-1),measureWeights(:,:,2:end),Tn2_par),diss_par),3);
                                        imwrite(aggregated, agg_file);
                                    end

                                    %% Borda — só se não existir
                                    if isempty(imBdry)
                                        [~, imBdry] = getBoundaries(aggregated, inf);
                                        imwrite(imBdry, edge_file);
                                    end

                                    %% Avaliação — igual ao Código 1
                                    S     = load(gt_path);
                                    gf    = fieldnames(S);
                                    gtImg = S.(gf{1});
                                    imgBdry = logical(imBdry / 255);
                                    resAgg  = ComparisonResiduals('ejBCM-F', imgBdry, gtImg, 0.025);
                                    resAgg  = sortrows(resAgg, size(resAgg,2), 'descend');
                                    parsave_mat(res_file, resAgg);
                                end

                                local_results{end+1} = struct( ...
                                    'smooth',    sm_par,   ...
                                    'T_norm1',   Tn1_par,  ...
                                    'T_norm2',   Tn2_par,  ...
                                    'aggFun',    agg_par,  ...
                                    'colorAgg',  ca_par,   ...
                                    'diss',      diss_par, ...
                                    'File',      img_base, ...
                                    'Residuals', resAgg(1,:));

                            catch ME
                                err_msg = sprintf('[%s] %s | F1:%s F2:%s | %s\nErro: %s\n', ...
                                    char(datetime('now')), img_base, Tn1_par, Tn2_par, diss_par, ME.message);
                                send(dq_error, err_msg);
                            end
                        end
                    end
                end
            end
        end
    end

    results_cell_all{im} = local_results;
    send(dq_eta, []);
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% CONVERSÃO PARA TABLE
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results_all = {};
for i = 1:numel(results_cell_all)
    block = results_cell_all{i};
    if iscell(block) && ~isempty(block)
        results_all = [results_all, block]; %#ok<AGROW>
    end
end

if isempty(results_all)
    results_table = table();
else
    flat         = [results_all{:}];
    results_table = table( ...
        {flat.smooth}',   {flat.T_norm1}', {flat.T_norm2}', ...
        {flat.aggFun}',   {flat.colorAgg}',{flat.diss}',    ...
        {flat.File}',     {flat.Residuals}', ...
        'VariableNames', {'smooth','T_norm1','T_norm2','aggFun','colorAgg','diss','File','Residuals'});
end

save(fullfile(fold_tables,'results_table_full.mat'), 'results_table', '-v7.3');

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% SUMMARY
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if ~isempty(results_table)
    combVars  = {'smooth','T_norm1','T_norm2','aggFun','colorAgg','diss'};
    [G, comb] = findgroups(results_table(:, combVars));

    resM      = vertcat(results_table.Residuals{:});
    meanStats = splitapply(@(x) mean(x,1),   resM, G);
    medStats  = splitapply(@(x) median(x,1), resM, G);

    comboNames = strcat(comb.smooth,'_',comb.aggFun,'_', ...
                        comb.T_norm1,'_',comb.T_norm2,'_', ...
                        comb.colorAgg,'_',comb.diss);

    summary_table = table( ...
        comboNames, ...
        meanStats(:,1), meanStats(:,2), meanStats(:,3), ...
        medStats(:,1),  medStats(:,2),  medStats(:,3), ...
        'VariableNames', {'METHOD','Prec_mean','Rec_mean','F_mean', ...
                          'Prec_med','Rec_med','F_med'});

    save(fullfile(fold_tables,'summary_table.mat'), 'summary_table', '-v7.3');
    disp(summary_table);
end

disp('Concluído.');

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FUNÇÕES AUXILIARES
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function parsave_mat(fpath, resAgg) %#ok<DEFNU>
    save(fpath, 'resAgg');
end

function printETA(start_time, total_imgs)
    persistent completed;
    if isempty(completed), completed = 0; end
    completed = completed + 1;

    elapsed       = toc(start_time);
    rate          = elapsed / completed;
    remaining_sec = rate * (total_imgs - completed);

    if remaining_sec < 60
        eta_str = sprintf('%.0f seg', remaining_sec);
    elseif remaining_sec < 3600
        eta_str = sprintf('%.1f min', remaining_sec / 60);
    else
        eta_str = sprintf('%.2f horas', remaining_sec / 3600);
    end

    fprintf('[%d/%d] ETA: %s\n', completed, total_imgs, eta_str);
    if completed == total_imgs, clear completed; end
end

function logErrorToFile(file_path, msg)
    fid = fopen(file_path, 'a');
    if fid > 0
        fprintf(fid, '%s\n', msg);
        fclose(fid);
    end
    fprintf(2, '%s', msg);
end