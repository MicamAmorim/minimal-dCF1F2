function EnsembleCrossAgg_cached_clean_validation_dCF1F2_octave(dataset_root, output_root)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% FULL EXPERIMENT OCTAVE – D-XCF1F2 com pares ordenados de T-normas
%
% Versao adaptada para GNU Octave/Linux a partir do script MATLAB original:
% - remove gcp/parpool/parfor/parallel.pool.DataQueue;
% - remove waitbar grafico e usa progresso no terminal;
% - troca datetime por datestr(now);
% - evita table/findgroups/splitapply, salvando structs + CSV;
% - troca save -v7.3 por -mat7-binary, compativel com Octave;
% - usa caminhos Linux/relativos ao repositorio.
%
% Uso recomendado, a partir da raiz do repositorio:
%
% octave --eval "pkg load image; pkg load statistics; pkg load io; pkg load optim; pkg load signal; pkg load control; addpath(genpath(pwd)); EnsembleCrossAgg_cached_clean_validation_dCF1F2_octave"
%
% Opcional:
% octave --eval "addpath(genpath(pwd)); EnsembleCrossAgg_cached_clean_validation_dCF1F2_octave('/caminho/dataset','/caminho/output')"
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

clc;
close all;

load_octave_packages();

repo_root = find_repo_root();

KITT_COMP_MEASURES_PATH = fullfile(repo_root, 'kitt', 'boundaryImageComparison');
KITT_IMP_PATH           = fullfile(repo_root, 'kitt', 'generalImageProcessing');
EXTERNAL_PATH_1         = fullfile(repo_root, 'external');
EXTERNAL_PATH_2         = fullfile(repo_root, 'extern');
EXTERNAL_PATH_3         = fullfile(repo_root, 'NeuroInpired', 'NEFCI', 'src', 'external');

safe_addpath(KITT_COMP_MEASURES_PATH);
safe_addpath(KITT_IMP_PATH);
  % safe_addpath(EXTERNAL_PATH_1); % pasta external nao existe na raiz
safe_addpath(EXTERNAL_PATH_2);
safe_addpath(EXTERNAL_PATH_3);
  % addpath(genpath(repo_root)); % DESATIVADO: lento no Octave

%% PATHS
if nargin < 1 || isempty(dataset_root)
    dataset_root = fullfile(repo_root, 'Datasets', 'UDED', 'dataset');
end

if nargin < 2 || isempty(output_root)
    output_root = fullfile(repo_root, 'Datasets', 'UDED', 'ResearchData', 'D_CF1F2_pairs_octave');
end

img_folder = fullfile(dataset_root, 'images', 'test');
gt_folder  = fullfile(dataset_root, 'ground_truth', 'test');

fold_canny_mat = fullfile(output_root, 'Canny_mat');
fold_sm        = fullfile(output_root, 'sm');
fold_aggs      = fullfile(output_root, 'Aggregations');
fold_tables    = fullfile(output_root, 'tables');

ensure_dir(fold_canny_mat);
ensure_dir(fold_sm);
ensure_dir(fold_aggs);
ensure_dir(fold_tables);

fprintf('Repo root   : %s\n', repo_root);
fprintf('Dataset root: %s\n', dataset_root);
fprintf('Output root : %s\n', output_root);
fprintf('Image folder: %s\n', img_folder);
fprintf('GT folder   : %s\n', gt_folder);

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

dissimilarityList = { ...
    'abs_diff', 'diff_square', 'sqrt_abs_diff', 'sqrt_abs_abs_diff', ...
    'abs_diff_squares', 'diff_sqrt_square'};

init_value = 1.0;
f_value    = 2.25;
inc        = 0.25;

canny_table_out    = false;
save_smoothed_imgs = true;

img_files = dir(fullfile(img_folder, '*.png'));

if isempty(img_files)
    error('Nenhuma imagem PNG encontrada em: %s', img_folder);
end

thr_values = init_value:inc:f_value;
n_thr      = numel(thr_values);

total_imgs = numel(img_files);
start_time = tic;

error_file = fullfile(output_root, 'erros.txt');
if file_exists(error_file)
    delete(error_file);
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FASE 1 — CACHE CANNY
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp('FASE 1 - cache Canny');

for im = 1:numel(img_files)
    [~, img_base_pre, ~] = fileparts(img_files(im).name);
    ensure_dir(fullfile(fold_canny_mat, img_base_pre));
    ensure_dir(fullfile(fold_sm,        img_base_pre));
end

for im = 1:numel(img_files)
    img_name = img_files(im).name;
    [~, img_base, ~] = fileparts(img_name);
    img_path = fullfile(img_folder, img_name);

    fprintf('[FASE 1] Imagem %d/%d: %s\n', im, total_imgs, img_name);

    fold_canny_img = fullfile(fold_canny_mat, img_base);
    fold_sm_img    = fullfile(fold_sm,        img_base);

    img_rgb = im2double(imread(img_path));

    for sm = 1:numel(smoothingMethods)
        smoothingMethod = smoothingMethods{sm};

        switch smoothingMethod
            case 'none'
                red_sm   = img_rgb(:,:,1);
                green_sm = img_rgb(:,:,2);
                blue_sm  = img_rgb(:,:,3);

            case 'gauss'
                red_sm   = imSmoother(img_rgb(:,:,1), 'gauss', sigma);
                green_sm = imSmoother(img_rgb(:,:,2), 'gauss', sigma);
                blue_sm  = imSmoother(img_rgb(:,:,3), 'gauss', sigma);

            case 'mshift'
                red_sm   = imSmoother(img_rgb(:,:,1)*255, 'mshift', spatialSupport, tonalSupport, stopCondition);
                green_sm = imSmoother(img_rgb(:,:,2)*255, 'mshift', spatialSupport, tonalSupport, stopCondition);
                blue_sm  = imSmoother(img_rgb(:,:,3)*255, 'mshift', spatialSupport, tonalSupport, stopCondition);

            case 'grav'
                red_sm   = imSmoother(img_rgb(:,:,1), 'grav', grav);
                green_sm = imSmoother(img_rgb(:,:,2), 'grav', grav);
                blue_sm  = imSmoother(img_rgb(:,:,3), 'grav', grav);

            otherwise
                error('Metodo de suavizacao desconhecido: %s', smoothingMethod);
        end

        if save_smoothed_imgs
            sm_file = fullfile(fold_sm_img, sprintf('%s_%s.jpg', smoothingMethod, img_base));
            if ~file_exists(sm_file)
                sm_rgb = cat(3, red_sm, green_sm, blue_sm);
                sm_rgb = sm_rgb ./ (max(sm_rgb(:)) + eps);
                imwrite(sm_rgb, sm_file);
            end
        end

        for ca = 1:numel(colorAggList)
            colorAgg = colorAggList{ca};

            for ti = 1:n_thr
                thr = thr_values(ti);
                mat_name = sprintf('%0.2f_%s_%s_%s.mat', thr, smoothingMethod, colorAgg, img_base);
                mat_path = fullfile(fold_canny_img, mat_name);

                if file_exists(mat_path)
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
                    otherwise
                        error('Agregador de cor desconhecido: %s', colorAgg);
                end

                imgFeat = imgFeat ./ (max(imgFeat(:)) + eps);
                save_mat7(mat_path, 'imgFeat');
            end
        end
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FASE 2 — AGREGAÇÃO
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
disp('FASE 2 - agregações');

% Pre-cria todas as pastas antes do processamento.
for sm = 1:numel(smoothingMethods)
    for agg = 1:numel(aggregationFunctions)
        for ca = 1:numel(colorAggList)
            for tn1 = 1:numel(T_norms)
                for tn2 = 1:numel(T_norms)
                    for dss = 1:numel(dissimilarityList)
                        fold_cfg_root = fullfile(fold_aggs, ...
                            sprintf('%s_%s_%s_%s_%s_%s', aggregationFunctions{agg}, ...
                            T_norms{tn1}, T_norms{tn2}, colorAggList{ca}, ...
                            smoothingMethods{sm}, dissimilarityList{dss}));

                        ensure_dir(fold_cfg_root);

                        for k = 1:numel(img_files)
                            [~, img_base_pre, ~] = fileparts(img_files(k).name);
                            ensure_dir(fullfile(fold_cfg_root, img_base_pre));
                        end
                    end
                end
            end
        end
    end
end

results_all = {};
canny_all   = {};

for im = 1:numel(img_files)
    [~, img_base, ~] = fileparts(img_files(im).name);
    gt_path = fullfile(gt_folder, [img_base '.mat']);

    print_eta(im, total_imgs, start_time, img_base);

    if ~file_exists(gt_path)
        logErrorToFile(error_file, sprintf('[%s] GT ausente para imagem: %s | Caminho: %s\n', ...
            datestr(now), img_base, gt_path));
        continue;
    end

    S = load(gt_path);
    gf = fieldnames(S);
    gtImg = S.(gf{1});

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

                if ~file_exists(mat_path)
                    logErrorToFile(error_file, sprintf('[%s] MAT Canny ausente: %s\n', datestr(now), mat_path));
                    continue;
                end

                tmpFeat = load(mat_path, 'imgFeat');

                if isempty(matrix_t)
                    [h, w] = size(tmpFeat.imgFeat);
                    matrix_t = zeros(h, w, n_thr);
                end

                matrix_t(:,:,ti) = tmpFeat.imgFeat;

                if canny_table_out
                    [~, cannyBin] = getBoundaries(tmpFeat.imgFeat, inf);
                    res = ComparisonResiduals('ejBCM-F', logical(cannyBin/255), gtImg, 0.025);
                    res = sortrows_desc(res, size(res,2));

                    canny_all{end+1} = make_result_struct(sm_par, 'N/A', 'N/A', ...
                        'Canny_Base', ca_par, 'N/A', img_base, res(1,:), thr);
                end
            end

            if isempty(matrix_t)
                continue;
            end

            N = size(matrix_t, 3);
            if N < 2
                continue;
            end

            imgPwinOrd = sort(matrix_t, 3, 'ascend');
            measureWeights = permute(powerMeasure(N, 0.5), [1 3 2]);

            for agg = 1:numel(aggregationFunctions)
                agg_par = aggregationFunctions{agg};

                for tn1 = 1:numel(T_norms)
                    Tn1_par = T_norms{tn1};

                    for tn2 = 1:numel(T_norms)
                        Tn2_par = T_norms{tn2};

                        % Matrizes-base computadas uma vez para todas as dissimilaridades.
                        part1 = Fagg(imgPwinOrd(:,:,2:N),   measureWeights(:,:,2:end), Tn1_par);
                        part2 = Fagg(imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn2_par);

                        for dss = 1:numel(dissimilarityList)
                            diss_par = dissimilarityList{dss};

                            fold_cfg_root = fullfile(fold_aggs, ...
                                sprintf('%s_%s_%s_%s_%s_%s', agg_par, Tn1_par, ...
                                Tn2_par, ca_par, sm_par, diss_par));

                            d = fullfile(fold_cfg_root, img_base);
                            ensure_dir(d);

                            res_file  = fullfile(d, 'resAgg.mat');
                            agg_file  = fullfile(d, ['map_' img_base '.jpg']);
                            edge_file = fullfile(d, ['agg_' img_base '.jpg']);

                            try
                                if file_exists(res_file)
                                    tmp = load(res_file, 'resAgg');
                                    resAgg = tmp.resAgg;
                                else
                                    aggregated = [];
                                    imBdry     = [];

                                    if file_exists(agg_file)
                                        aggregated = im2double(imread(agg_file));
                                    end

                                    if file_exists(edge_file)
                                        imBdry = imread(edge_file);
                                    end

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
                                    resAgg  = sortrows_desc(resAgg, size(resAgg,2));

                                    save_result_mat(res_file, resAgg);
                                end

                                results_all{end+1} = make_result_struct(sm_par, Tn1_par, Tn2_par, ...
                                    agg_par, ca_par, diss_par, img_base, resAgg(1,:), NaN);

                            catch ME
                                err_msg = sprintf('[%s] Imagem: %s | T-norms: %s x %s | Diss: %s\nErro: %s\n', ...
                                    datestr(now), img_base, Tn1_par, Tn2_par, diss_par, ME.message);
                                logErrorToFile(error_file, err_msg);
                                continue;
                            end
                        end
                    end
                end
            end
        end
    end
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% SALVAMENTO FINAL
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
results_struct = cell_to_struct_array(results_all);
canny_struct   = cell_to_struct_array(canny_all);

save_mat7(fullfile(fold_tables, 'results_struct_full.mat'), 'results_struct');
save_mat7(fullfile(fold_tables, 'canny_struct_full.mat'),   'canny_struct');

write_results_csv(fullfile(fold_tables, 'results_struct_full.csv'), results_struct, false);
write_results_csv(fullfile(fold_tables, 'canny_struct_full.csv'),   canny_struct,   true);

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% SUMMARY
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
if ~isempty(results_struct)
    summary_struct = compute_summary(results_struct);
    save_mat7(fullfile(fold_tables, 'summary_struct.mat'), 'summary_struct');
    write_summary_csv(fullfile(fold_tables, 'summary_struct.csv'), summary_struct);
else
    summary_struct = struct([]);
    save_mat7(fullfile(fold_tables, 'summary_struct.mat'), 'summary_struct');
end

disp('Concluido. Verifique erros.txt caso haja falhas registradas.');
fprintf('Resultados em: %s\n', fold_tables);

end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% FUNCOES AUXILIARES
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function load_octave_packages()
    if exist('OCTAVE_VERSION', 'builtin')
        pkgs = {'image', 'statistics', 'io', 'optim', 'signal', 'control'};
        for i = 1:numel(pkgs)
            try
                pkg('load', pkgs{i});
            catch
                fprintf(2, 'Aviso: pacote Octave nao carregado: %s\n', pkgs{i});
            end
        end
    end
end

function repo_root = find_repo_root()
    repo_root = pwd;

    if exist(fullfile(repo_root, 'kitt'), 'dir') || exist(fullfile(repo_root, 'Datasets'), 'dir')
        return;
    end

    f = mfilename('fullpath');
    if isempty(f)
        return;
    end

    d = fileparts(f);
    candidates = { ...
        d, ...
        fullfile(d, '..'), ...
        fullfile(d, '..', '..'), ...
        fullfile(d, '..', '..', '..'), ...
        fullfile(d, '..', '..', '..', '..')};

    for i = 1:numel(candidates)
        c = canonical_path(candidates{i});
        if exist(fullfile(c, 'kitt'), 'dir') || exist(fullfile(c, 'Datasets'), 'dir')
            repo_root = c;
            return;
        end
    end
end

function p = canonical_path(p)
    old = pwd;
    if exist(p, 'dir')
        cd(p);
        p = pwd;
        cd(old);
    end
end

function safe_addpath(p)
    if exist(p, 'dir')
        addpath(p);
    else
        fprintf(2, 'Aviso: pasta nao encontrada para addpath: %s\n', p);
    end
end

function ensure_dir(d)
    if ~exist(d, 'dir')
        mkdir(d);
    end
end

function tf = file_exists(f)
    tf = exist(f, 'file') == 2;
end

function save_mat7(fpath, varname)
    cmd = sprintf('save(''-mat7-binary'', ''%s'', ''%s'');', escape_quotes(fpath), varname);
    evalin('caller', cmd);
end

function save_result_mat(fpath, resAgg)
    save('-mat7-binary', fpath, 'resAgg');
end

function s = escape_quotes(s)
    s = strrep(s, '''''', '');
end

function st = make_result_struct(smooth, T_norm1, T_norm2, aggFun, colorAgg, diss, File, Residuals, thr)
    st = struct();
    st.smooth    = smooth;
    st.T_norm1   = T_norm1;
    st.T_norm2   = T_norm2;
    st.aggFun    = aggFun;
    st.colorAgg  = colorAgg;
    st.diss      = diss;
    st.File      = File;
    st.Residuals = Residuals;
    st.thr       = thr;
end

function arr = cell_to_struct_array(c)
    if isempty(c)
        arr = struct([]);
    else
        arr = [c{:}];
    end
end

function print_eta(current_img, total_imgs, start_time, img_base)
    elapsed = toc(start_time);

    if current_img <= 1
        remaining_sec = NaN;
    else
        rate = elapsed / (current_img - 1);
        remaining_sec = rate * (total_imgs - current_img + 1);
    end

    if isnan(remaining_sec)
        eta_str = 'calculando...';
    elseif remaining_sec < 60
        eta_str = sprintf('%.0f seg', remaining_sec);
    elseif remaining_sec < 3600
        eta_str = sprintf('%.1f min', remaining_sec / 60);
    else
        eta_str = sprintf('%.2f horas', remaining_sec / 3600);
    end

    fprintf('[FASE 2] Imagem %d/%d: %s | ETA: %s\n', current_img, total_imgs, img_base, eta_str);
end

function logErrorToFile(file_path, msg)
    fid = fopen(file_path, 'a');
    if fid > 0
        fprintf(fid, '%s\n', msg);
        fclose(fid);
    end
    fprintf(2, '%s\n', msg);
end

function write_results_csv(fpath, arr, include_thr)
    fid = fopen(fpath, 'w');
    if fid < 0
        fprintf(2, 'Nao foi possivel escrever CSV: %s\n', fpath);
        return;
    end

    if include_thr
        fprintf(fid, 'smooth,thr,T_norm1,T_norm2,aggFun,colorAgg,diss,File,Prec,Rec,F\n');
    else
        fprintf(fid, 'smooth,T_norm1,T_norm2,aggFun,colorAgg,diss,File,Prec,Rec,F\n');
    end

    for i = 1:numel(arr)
        r = arr(i).Residuals;
        if isempty(r)
            vals = [NaN NaN NaN];
        else
            vals = r(1, 1:min(3, numel(r)));
            if numel(vals) < 3
                vals(end+1:3) = NaN;
            end
        end

        if include_thr
            fprintf(fid, '%s,%.8g,%s,%s,%s,%s,%s,%s,%.12g,%.12g,%.12g\n', ...
                csv_escape(arr(i).smooth), arr(i).thr, csv_escape(arr(i).T_norm1), ...
                csv_escape(arr(i).T_norm2), csv_escape(arr(i).aggFun), ...
                csv_escape(arr(i).colorAgg), csv_escape(arr(i).diss), ...
                csv_escape(arr(i).File), vals(1), vals(2), vals(3));
        else
            fprintf(fid, '%s,%s,%s,%s,%s,%s,%s,%.12g,%.12g,%.12g\n', ...
                csv_escape(arr(i).smooth), csv_escape(arr(i).T_norm1), ...
                csv_escape(arr(i).T_norm2), csv_escape(arr(i).aggFun), ...
                csv_escape(arr(i).colorAgg), csv_escape(arr(i).diss), ...
                csv_escape(arr(i).File), vals(1), vals(2), vals(3));
        end
    end

    fclose(fid);
end

function out = csv_escape(x)
    if isnumeric(x)
        x = num2str(x);
    end
    x = char(x);
    x = strrep(x, '"', '""');
    out = ['"' x '"'];
end

function summary = compute_summary(results_struct)
    keys = {};
    bucket = {};

    for i = 1:numel(results_struct)
        r = results_struct(i);
        key = [r.smooth '||' r.T_norm1 '||' r.T_norm2 '||' r.aggFun '||' r.colorAgg '||' r.diss];

        idx = find(strcmp(keys, key), 1);

        vals = r.Residuals;
        if isempty(vals)
            vals = [NaN NaN NaN];
        else
            vals = vals(1, 1:min(3, numel(vals)));
            if numel(vals) < 3
                vals(end+1:3) = NaN;
            end
        end

        if isempty(idx)
            keys{end+1} = key;
            bucket{end+1} = vals;
        else
            bucket{idx} = [bucket{idx}; vals];
        end
    end

    summary = struct([]);

    for i = 1:numel(keys)
        parts = strsplit(keys{i}, '||');
        M = bucket{i};

        s = struct();
        s.smooth   = parts{1};
        s.T_norm1  = parts{2};
        s.T_norm2  = parts{3};
        s.aggFun   = parts{4};
        s.colorAgg = parts{5};
        s.diss     = parts{6};
        s.METHOD   = [s.smooth '_' s.aggFun '_' s.T_norm1 '_' s.T_norm2 '_' s.colorAgg '_' s.diss];

        s.Prec_mean = mean(M(:,1));
        s.Rec_mean  = mean(M(:,2));
        s.F_mean    = mean(M(:,3));

        s.Prec_med  = median(M(:,1));
        s.Rec_med   = median(M(:,2));
        s.F_med     = median(M(:,3));

        summary(end+1) = s;
    end
end

function write_summary_csv(fpath, summary)
    fid = fopen(fpath, 'w');
    if fid < 0
        fprintf(2, 'Nao foi possivel escrever CSV: %s\n', fpath);
        return;
    end

    fprintf(fid, 'METHOD,smooth,T_norm1,T_norm2,aggFun,colorAgg,diss,Prec_mean,Rec_mean,F_mean,Prec_med,Rec_med,F_med\n');

    for i = 1:numel(summary)
        s = summary(i);
        fprintf(fid, '%s,%s,%s,%s,%s,%s,%s,%.12g,%.12g,%.12g,%.12g,%.12g,%.12g\n', ...
            csv_escape(s.METHOD), csv_escape(s.smooth), csv_escape(s.T_norm1), ...
            csv_escape(s.T_norm2), csv_escape(s.aggFun), csv_escape(s.colorAgg), ...
            csv_escape(s.diss), s.Prec_mean, s.Rec_mean, s.F_mean, ...
            s.Prec_med, s.Rec_med, s.F_med);
    end

    fclose(fid);
end

function B = sortrows_desc(A, col)
%SORTROWS_DESC Compatibilidade para Octave.
% Ordena matriz A pela coluna col em ordem decrescente.

    if isempty(A)
        B = A;
        return;
    end

    [~, idx] = sort(A(:, col), 'descend');
    B = A(idx, :);
end
