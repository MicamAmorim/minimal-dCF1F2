%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% RECALC_FNA_FNA_PAR — versão paralela
% Relê map_*.jpg — apenas par FNA x FNA, recomputa bordas e métricas
% idêntico ao Código 1 (logical(imBdry/255), sem normalização do mapa)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clc; clearvars; close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
KITT_IMP_PATH           = '../../kitt/generalImageProcessing';
EXTERNAL_PATH           = './external/';
addpath(KITT_COMP_MEASURES_PATH, KITT_IMP_PATH, EXTERNAL_PATH);

%% POOL --------------------------------------------------------------------
p = gcp('nocreate');
if isempty(p), parpool('local'); end

%% PATHS -------------------------------------------------------------------
dataset_root = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/';
output_root  = 'D:/EdgeDetection_Agg/Ensemble-Cross-Agg/ResearchData/CF1F2_dominance';

gt_folder   = fullfile(dataset_root, 'ground_truth/test/');
fold_aggs   = fullfile(output_root,  'Aggregations');
fold_tables = fullfile(output_root,  'tables');
if ~exist(fold_tables,'dir'), mkdir(fold_tables); end

%% PARAMS ------------------------------------------------------------------
T_norms = {'min','prod','lukasiewicz','hamacher','DP','OB','OmM','ODiv', ...
           'GM','HM','sine','CF','CL','AVG','RS','GL','FBPC', ...
           'FNA','FNA2','FIM','FIP'};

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

%% MONTAR LISTA PLANA DE TAREFAS ------------------------------------------
% Cada tarefa = (cfg_name, img_base) — facilita o parfor
fprintf('Listando tarefas...\n');

cfg_dirs = dir(fold_aggs);
cfg_dirs = cfg_dirs([cfg_dirs.isdir] & ~ismember({cfg_dirs.name},{'.','..'}));

task_cfg = {};   % nome da pasta de configuração
task_img = {};   % nome base da imagem

for c = 1:numel(cfg_dirs)
    cfg_name = cfg_dirs(c).name;
    parts    = strsplit(cfg_name, '_');
    if numel(parts) < 6, continue; end

    Tn1_par = parts{2};
    Tn2_par = parts{3};
    if ~isKey(name2idx, Tn1_par) || ~isKey(name2idx, Tn2_par), continue; end
    if ~validPairMask(name2idx(Tn1_par), name2idx(Tn2_par)),   continue; end

    % Filtro: apenas FNA x FNA
    if ~(strcmp(Tn1_par,'FNA') && strcmp(Tn2_par,'FNA')), continue; end

    cfg_path = fullfile(fold_aggs, cfg_name);
    img_dirs = dir(cfg_path);
    img_dirs = img_dirs([img_dirs.isdir] & ~ismember({img_dirs.name},{'.','..'}));

    for k = 1:numel(img_dirs)
        task_cfg{end+1} = cfg_name;       %#ok<AGROW>
        task_img{end+1} = img_dirs(k).name; %#ok<AGROW>
    end
end

total_tasks = numel(task_cfg);
fprintf('Total de tarefas: %d\n', total_tasks);

%% ETA via DataQueue -------------------------------------------------------
start_time = tic;
dq_eta     = parallel.pool.DataQueue;
afterEach(dq_eta, @(~) printETA(start_time, total_tasks));

%% PARFOR ------------------------------------------------------------------
results_cell = cell(total_tasks, 1);

parfor t = 1:total_tasks
    cfg_name = task_cfg{t};
    img_base = task_img{t};

    parts    = strsplit(cfg_name, '_');
    agg_par  = parts{1};
    Tn1_par  = parts{2};
    Tn2_par  = parts{3};
    ca_par   = parts{4};
    sm_par   = parts{5};
    diss_par = parts{6};

    d         = fullfile(fold_aggs, cfg_name, img_base);
    agg_file  = fullfile(d, ['map_' img_base '.jpg']);
    edge_file = fullfile(d, ['agg_' img_base '.jpg']);
    res_file  = fullfile(d, 'resAgg.mat');
    gt_path   = fullfile(gt_folder, [img_base '.mat']);

    results_cell{t} = [];   % default vazio

    if ~isfile(agg_file) || ~isfile(gt_path)
        send(dq_eta, []);
        continue;
    end

    try
        aggregated = im2double(imread(agg_file));

        rawRange = max(aggregated(:)) - min(aggregated(:));
        if rawRange < 1e-12
            imBdry = uint8(zeros(size(aggregated)));
        else
            [~, imBdry] = getBoundaries(aggregated, inf);
        end

        imwrite(imBdry, edge_file);

        imgBdry = logical(imBdry / 255);

        if ~any(imgBdry(:))
            send(dq_eta, []);
            continue;
        end

        S     = load(gt_path);
        gf    = fieldnames(S);
        gtImg = S.(gf{1});

        resAgg = ComparisonResiduals('ejBCM-F', imgBdry, gtImg, 0.025);
        resAgg = sortrows(resAgg, size(resAgg,2), 'descend');

        parsave_mat(res_file, resAgg);

        results_cell{t} = struct( ...
            'smooth',    sm_par,  ...
            'T_norm1',   Tn1_par, ...
            'T_norm2',   Tn2_par, ...
            'aggFun',    agg_par, ...
            'colorAgg',  ca_par,  ...
            'diss',      diss_par,...
            'File',      img_base,...
            'Residuals', resAgg(1,:));

    catch ME
        fprintf(2, '[ERRO] %s / %s: %s\n', cfg_name, img_base, ME.message);
    end

    send(dq_eta, []);
end

%% CONVERTER PARA TABLE ----------------------------------------------------
valid = ~cellfun(@isempty, results_cell);
flat  = [results_cell{valid}];

if isempty(flat)
    results_table = table();
else
    results_table = table( ...
        {flat.smooth}',    {flat.T_norm1}', {flat.T_norm2}', ...
        {flat.aggFun}',    {flat.colorAgg}',{flat.diss}',    ...
        {flat.File}',      {flat.Residuals}', ...
        'VariableNames', {'smooth','T_norm1','T_norm2','aggFun','colorAgg','diss','File','Residuals'});
end

save(fullfile(fold_tables,'results_table_full.mat'), 'results_table', '-v7.3');
fprintf('\nresults_table salva: %d linhas.\n', height(results_table));

%% SUMMARY TABLE -----------------------------------------------------------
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

function printETA(start_time, total_tasks)
    persistent completed;
    if isempty(completed), completed = 0; end
    completed = completed + 1;

    elapsed       = toc(start_time);
    rate          = elapsed / completed;
    remaining_sec = rate * (total_tasks - completed);

    if remaining_sec < 60
        eta_str = sprintf('%.0f seg', remaining_sec);
    elseif remaining_sec < 3600
        eta_str = sprintf('%.1f min', remaining_sec / 60);
    else
        eta_str = sprintf('%.2f horas', remaining_sec / 3600);
    end

    fprintf('[%d/%d] ETA: %s\n', completed, total_tasks, eta_str);

    if completed == total_tasks, clear completed; end
end