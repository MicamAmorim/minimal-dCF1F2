%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT PARALELO – D-XCF1F2 com pares ordenados de T-normas
% Otimizado (Cache na memória), Laço de Dissimilaridade e Log de Erros
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clc; clearvars; close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';
addpath(KITT_COMP_MEASURES_PATH, KITT_IMP_PATH, EXTERNAL_PATH);

%% POOL
p = gcp('nocreate');
if ~isempty(p)
    delete(p);
end
parpool('local');

%% PATHS
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/minimal-dCF1F2/Datasets/UDED/dataset';
output_root  = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/minimal-dCF1F2/Datasets/UDED/ResearchData/D_CF1F2_pairs';

img_folder = fullfile(dataset_root,'images/test/');
gt_folder  = fullfile(dataset_root,'ground_truth/test/');
fold_canny_mat = fullfile(output_root,'Canny_mat');
fold_sm        = fullfile(output_root,'sm');
fold_aggs      = fullfile(output_root,'Aggregations');
fold_tables    = fullfile(output_root,'tables');

if ~exist(fold_canny_mat,'dir'), mkdir(fold_canny_mat); end
if ~exist(fold_sm,'dir'),        mkdir(fold_sm);        end
if ~exist(fold_aggs,'dir'),      mkdir(fold_aggs);      end
if ~exist(fold_tables,'dir'),    mkdir(fold_tables);    end

%% PARAMS
smoothingMethods = {'none'};   % {'none','gauss','mshift','grav'}
sigma            = 2;
spatialSupport   = 7;
tonalSupport     = 7;
stopCondition    = .1;

grav.iterations       = 20;
grav.minDistInfFactor = .3;
grav.gConst           = .01;
grav.colorFactor      = 3;
grav.colorMetric      = 'euc';
grav.posMetric        = 'euc';

T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv', ...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC', ...
           'FNA','FNA2','FIM','FIP'};
aggregationFunctions = {'D-XCF1F2'};
colorAggList         = {'SqSum','max','mean'};

% --- LISTA COMPLETA DE DISSIMILARIDADES ---
dissimilarityList = { ...
    'abs_diff', 'diff_square', 'sqrt_abs_diff', 'sqrt_abs_abs_diff', ...
    'abs_diff_squares', 'diff_sqrt_square'};%, ...
    %'restricted_dissimilarity_1', 'restricted_dissimilarity_2', ...
    %'restricted_dissimilarity_3', 'restricted_dissimilarity_4'};'diff_sqrt_sqrt'

init_value = 1.0;
f_value    = 2.25;
inc        = 0.25;
canny_table_out    = false; % Desligado para focar na agregação
save_smoothed_imgs = true;

img_files = dir(fullfile(img_folder,'*.png'));
thr_values = init_value:inc:f_value;
n_thr      = numel(thr_values);

%% Config ETA e Log de Erros
total_imgs = numel(img_files);
start_time = tic;
h_wait = waitbar(0, 'Calculando ETA...');

% Fila para a Barra de Progresso
dq_eta = parallel.pool.DataQueue;
afterEach(dq_eta, @(~) updateETA(h_wait, start_time, total_imgs));

% Fila para o Log de Erros
error_file = fullfile(output_root, 'erros.txt');
if isfile(error_file), delete(error_file); end % Limpa o log antigo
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
                thr = thr_values_par(ti);
                mat_name = sprintf('%0.2f_%s_%s_%s.mat', thr, smoothingMethod, colorAgg, img_base);
                mat_path = fullfile(fold_canny_img, mat_name);
                if isfile(mat_path)
                    continue;
                end
                
                [f1,~,~] = canny(red_sm,   thr);
                [f2,~,~] = canny(green_sm, thr);
                [f3,~,~] = canny(blue_sm,  thr);
                
                switch colorAgg
                    case 'SqSum'
                        imgFeat = sqrt(sum(cat(3,f1,f2,f3).^2, 3));
                    case 'max'
                        imgFeat = max(cat(3,f1,f2,f3), [], 3);
                    case 'mean'
                        imgFeat = mean(cat(3,f1,f2,f3), 3);
                end
                imgFeat = imgFeat ./ (max(imgFeat(:)) + eps);
                save(mat_path, 'imgFeat');   %#ok<PFBNS>
            end
        end
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FASE 2 — AGREGAÇÃO (OTIMIZADA)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp('FASE 2 - agregações');

% 1. Pré-criar todas as pastas ANTES do parfor
for sm = 1:numel(smoothingMethods)
    for agg = 1:numel(aggregationFunctions)
        for ca = 1:numel(colorAggList)
            for tn1 = 1:numel(T_norms)
                for tn2 = 1:numel(T_norms)
                    %if tn1 == tn2, continue; end
                    for dss = 1:numel(dissimilarityList)
                        fold_cfg_root = fullfile(fold_aggs, ...
                            sprintf('%s_%s_%s_%s_%s_%s', aggregationFunctions{agg}, ...
                            T_norms{tn1}, T_norms{tn2}, colorAggList{ca}, smoothingMethods{sm}, dissimilarityList{dss}));
                        if ~isfolder(fold_cfg_root)
                            mkdir(fold_cfg_root);
                        end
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
canny_cell_all   = cell(numel(img_files), 1);

parfor im = 1:numel(img_files)
    [~, img_base, ~] = fileparts(img_files(im).name);
    gt_path = fullfile(gt_folder, [img_base '.mat']);
    
    if ~isfile(gt_path)
        continue;
    end
    
    S = load(gt_path);
    gf = fieldnames(S);
    gtImg = S.(gf{1});
    
    local_results = {};
    local_canny   = {};
    
    for sm = 1:numel(smoothingMethods)
        sm_par = smoothingMethods{sm};
        fold_canny_img = fullfile(fold_canny_mat, img_base);
        
        for ca = 1:numel(colorAggList)
            ca_par = colorAggList{ca};
            
            matrix_t = []; 
            for ti = 1:n_thr
                thr = thr_values(ti);
                mat_name = sprintf('%0.2f_%s_%s_%s.mat', thr, sm_par, ca_par, img_base);
                mat_path = fullfile(fold_canny_img, mat_name);
                
                tmpFeat = load(mat_path, 'imgFeat');
                
                if isempty(matrix_t)
                    [h, w] = size(tmpFeat.imgFeat);
                    matrix_t = zeros(h, w, n_thr);
                end
                matrix_t(:,:,ti) = tmpFeat.imgFeat;
                
                if canny_table_out
                    [~, cannyBin] = getBoundaries(tmpFeat.imgFeat, inf);
                    res = ComparisonResiduals('ejBCM-F', logical(cannyBin/255), gtImg, 0.025);
                    res = sortrows(res, size(res,2), 'descend');
                    
                    local_canny{end+1} = struct( ...
                        'smooth', sm_par, 'thr', thr, ...
                        'T_norm1', 'N/A', 'T_norm2', 'N/A', ...
                        'aggFun', 'Canny_Base', 'colorAgg', ca_par, ...
                        'diss', 'N/A', 'File', img_base, 'Residuals', res(1,:) );
                end
            end
            
            N = size(matrix_t, 3);
            if N < 2, continue; end
            imgPwinOrd = sort(matrix_t, 3, 'ascend');
            measureWeights = permute(powerMeasure(N, 0.5), [1 3 2]);
            
            for agg = 1:numel(aggregationFunctions)
                agg_par = aggregationFunctions{agg};
                
                for tn1 = 1:numel(T_norms)
                    Tn1_par = T_norms{tn1};
                    for tn2 = 1:numel(T_norms)
                        Tn2_par = T_norms{tn2};
                        %if tn1 == tn2, continue; end
                        
                        % MATRIZES BASE computadas 1 vez para as N dissimilaridades
                        part1 = Fagg(imgPwinOrd(:,:,2:N), measureWeights(:,:,2:end), Tn1_par);
                        part2 = Fagg(imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn2_par);
                        
                        % --- LOOP DE DISSIMILARIDADE PROTEGIDO COM TRY-CATCH ---
                        for dss = 1:numel(dissimilarityList)
                            diss_par = dissimilarityList{dss};
                            
                            fold_cfg_root = fullfile(fold_aggs, ...
                                sprintf('%s_%s_%s_%s_%s_%s', agg_par, Tn1_par, Tn2_par, ca_par, sm_par, diss_par));
                            d = fullfile(fold_cfg_root, img_base);
                            
                            res_file  = fullfile(d, 'resAgg.mat');
                            agg_file  = fullfile(d, ['map_' img_base '.jpg']);
                            edge_file = fullfile(d, ['agg_' img_base '.jpg']);
                            
                            try
                                if isfile(res_file)
                                    tmp = load(res_file, 'resAgg');
                                    resAgg = tmp.resAgg;
                                else
                                    aggregated = [];
                                    imBdry     = [];
                                    
                                    if isfile(agg_file), aggregated = im2double(imread(agg_file)); end
                                    if isfile(edge_file), imBdry = imread(edge_file); end
                                    
                                    if isempty(aggregated)
                                        aggregated = min(1, imgPwinOrd(:,:,1) + sum(Diss(part1, part2, diss_par), 3));
                                        aggregated = aggregated ./ (max(aggregated(:)) + eps);
                                        imwrite(aggregated, agg_file);
                                    end
                                    
                                    if isempty(imBdry)
                                        [~, imBdry] = getBoundaries(aggregated, inf);
                                        imwrite(imBdry, edge_file);
                                    end
                                    
                                    imgBdry = logical(imBdry / 255);
                                    resAgg  = ComparisonResiduals('ejBCM-F', imgBdry, gtImg, 0.025);
                                    resAgg  = sortrows(resAgg, size(resAgg,2), 'descend');
                                    
                                    parsave_mat(res_file, resAgg); 
                                end
                                
                                local_results{end+1} = struct( ...
                                    'smooth', sm_par, 'T_norm1', Tn1_par, ...
                                    'T_norm2', Tn2_par, 'aggFun', agg_par, ...
                                    'colorAgg', ca_par, 'diss', diss_par, ...
                                    'File', img_base, 'Residuals', resAgg(1,:) );
                                    
                            catch ME
                                % Prepara a mensagem de erro e envia para a fila do arquivo
                                err_msg = sprintf('[%s] Imagem: %s | T-norms: %s x %s | Diss: %s\nErro: %s\n', ...
                                    char(datetime('now')), img_base, Tn1_par, Tn2_par, diss_par, ME.message);
                                send(dq_error, err_msg);
                                continue; % Pula esta dissimilaridade e vai para a próxima
                            end
                        end
                        % --- FIM LOOP DISSIMILARIDADE ---
                    end
                end
            end
        end
    end
    
    results_cell_all{im} = local_results;
    canny_cell_all{im}   = local_canny;
    send(dq_eta, []); % Atualiza a barra de progresso
end
close(h_wait);

results_all = [results_cell_all{:}];
canny_all   = [canny_cell_all{:}];

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% CONVERSÃO FINAL PARA TABLE
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
flat_results = [results_all{:}];
if isempty(flat_results)
    results_table = table();
else
    smooth_col    = {flat_results.smooth}';
    T_norm1_col   = {flat_results.T_norm1}';
    T_norm2_col   = {flat_results.T_norm2}';
    aggFun_col    = {flat_results.aggFun}';
    colorAgg_col  = {flat_results.colorAgg}';
    diss_col      = {flat_results.diss}';
    File_col      = {flat_results.File}';
    Residuals_col = {flat_results.Residuals}';
    results_table = table(smooth_col, T_norm1_col, T_norm2_col, aggFun_col, ...
                          colorAgg_col, diss_col, File_col, Residuals_col, ...
                          'VariableNames', ...
                          {'smooth','T_norm1','T_norm2','aggFun','colorAgg','diss','File','Residuals'});
end

flat_canny = {};
for i = 1:numel(canny_all)
    block = canny_all{i};
    if ~isempty(block)
        mask = ~cellfun(@isempty, block);
        flat_canny = [flat_canny; block(mask)];
    end
end

if isempty(flat_canny)
    canny_table = table();
else
    flat_canny_struct = [flat_canny{:}];
    smooth_col    = {flat_canny_struct.smooth}';
    thr_col       = [flat_canny_struct.thr]';
    T_norm1_col   = {flat_canny_struct.T_norm1}';
    T_norm2_col   = {flat_canny_struct.T_norm2}';
    aggFun_col    = {flat_canny_struct.aggFun}';
    colorAgg_col  = {flat_canny_struct.colorAgg}';
    diss_col      = {flat_canny_struct.diss}';
    File_col      = {flat_canny_struct.File}';
    Residuals_col = {flat_canny_struct.Residuals}';
    canny_table = table(smooth_col, thr_col, T_norm1_col, T_norm2_col, ...
                        aggFun_col, colorAgg_col, diss_col, File_col, Residuals_col, ...
                        'VariableNames', ...
                        {'smooth','thr','T_norm1','T_norm2','aggFun','colorAgg','diss','File','Residuals'});
end

save(fullfile(fold_tables,'results_table_full.mat'), 'results_table', '-v7.3');
save(fullfile(fold_tables,'canny_table_full.mat'),   'canny_table',   '-v7.3');

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% SUMMARY
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if ~isempty(results_table)
    combVars = {'smooth','T_norm1','T_norm2','aggFun','colorAgg','diss'};
    [G, comb] = findgroups(results_table(:, combVars));
    
    resM = vertcat(results_table.Residuals{:});
    meanStats = splitapply(@(x) mean(x,1),   resM, G);
    medStats  = splitapply(@(x) median(x,1), resM, G);
    
    comboNames = strcat(comb.smooth, '_', comb.aggFun, '_', ...
                        comb.T_norm1, '_', comb.T_norm2, '_', comb.colorAgg, '_', comb.diss);
                        
    summary_table = table( ...
        comboNames, ...
        meanStats(:,1), meanStats(:,2), meanStats(:,3), ...
        medStats(:,1),  medStats(:,2),  medStats(:,3), ...
        'VariableNames', {'METHOD','Prec_mean','Rec_mean','F_mean', ...
                          'Prec_med','Rec_med','F_med'});
    save(fullfile(fold_tables,'summary_table.mat'), 'summary_table', '-v7.3');
end
disp('Concluído. Verifique erros.txt caso haja falhas registradas.');

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FUNÇÕES AUXILIARES
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function parsave_mat(fpath, resAgg) %#ok<DEFNU>
    save(fpath, 'resAgg');
end

function updateETA(h_wait, start_time, total_imgs)
    persistent completed;
    if isempty(completed)
        completed = 0;
    end
    completed = completed + 1;
    
    elapsed = toc(start_time);
    rate = elapsed / completed;
    remaining_sec = rate * (total_imgs - completed);
    
    if remaining_sec < 60
        eta_str = sprintf('ETA: %.0f seg', remaining_sec);
    elseif remaining_sec < 3600
        eta_str = sprintf('ETA: %.1f min', remaining_sec / 60);
    else
        eta_str = sprintf('ETA: %.2f horas', remaining_sec / 3600);
    end
    
    msg = sprintf('Progresso: %d/%d | %s', completed, total_imgs, eta_str);
    waitbar(completed / total_imgs, h_wait, msg);
    
    if completed == total_imgs
        clear completed;
    end
end

% Função que escreve o erro no arquivo texto com segurança
function logErrorToFile(file_path, msg)
    fid = fopen(file_path, 'a');
    if fid > 0
        fprintf(fid, '%s\n', msg);
        fclose(fid);
    end
    % Opcional: também avisa no Command Window do MATLAB em vermelho
    fprintf(2, '%s', msg); 
end