%% runExperiment.m
% Launcher to execute the experiment with the 'dCC' function using t-norms 'prod', 'min', and 'lukasiewicz'.
%%% RODAR O EXPERIMENTO COMPLETO
% Clear the environment
clear all; close all; clc;

% Define the OS_MODE (adjust according to your operating system)
OS_MODE = 'windows'; % Options: 'linux', 'mac', 'windows'

% Define the ROOT_FOLDER based on OS_MODE
if strcmp(OS_MODE, 'linux')
    ROOT_FOLDER = '/home/lab/';
elseif strcmp(OS_MODE, 'mac')
    ROOT_FOLDER = '/Users/lab/Research/';
elseif strcmp(OS_MODE, 'windows')
    ROOT_FOLDER = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/';
else
    error('Unknown OS_MODE [%s]', OS_MODE);
end

% Define experiment parameters
Experiment.set = 'test';
Experiment.experimentName = 'dCCRestrictedExperiment';
Experiment.databaseName = 'BSDS5full';

% Define directories
Experiment.orgDir = [ROOT_FOLDER 'dataset/images/' Experiment.set '/']; % Original images
Experiment.gtBnDir = [ROOT_FOLDER 'dataset/ground_truth/' Experiment.set '/']; % Ground truth
Experiment.researchDataDir = [ROOT_FOLDER 'ResearchData/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];
Experiment.publishDataDir = [ROOT_FOLDER 'Publishing/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];

Experiment.smDir = [Experiment.researchDataDir 'sm/'];
Experiment.featImDir = [Experiment.researchDataDir 'featIm/'];
Experiment.featImDirColor = [Experiment.researchDataDir 'featImColor/'];
Experiment.bdryDir = [Experiment.researchDataDir 'bn/'];
Experiment.bdryPublishDir = [Experiment.publishDataDir 'bn/'];
Experiment.cpDir = [Experiment.researchDataDir 'cp/'];
Experiment.plotsDir = [Experiment.researchDataDir 'plots/'];
Experiment.tablesDir = [Experiment.researchDataDir 'tables/']; % Novo diretório para tabelas

% Define image ranges (adjust as needed)
Experiment.imagesRange = [1 200]; % Ajuste conforme necessário

% Create necessary directories
dirsToCreate = {Experiment.researchDataDir, Experiment.publishDataDir, Experiment.smDir, ...
                Experiment.featImDir, Experiment.featImDirColor, Experiment.bdryDir, ...
                Experiment.bdryPublishDir, Experiment.cpDir, Experiment.plotsDir, Experiment.tablesDir};
for i = 1:length(dirsToCreate)
    if ~exist(dirsToCreate{i}, 'dir')
        mkdir(dirsToCreate{i});
    end
end

% Define prefixes and file extensions
Experiment.smPrefix = 'sm-';
Experiment.ftPrefix = 'ft-';
Experiment.bdryPrefix = 'bdry-';
Experiment.cpPrefix = 'cp-';
Experiment.imageExt = 'png';
Experiment.orgImagesExt = 'jpg';
Experiment.dataExt = 'mat';

% Flags for image generation
Experiment.SmWriter = 1;
Experiment.FtWriter = 1;
Experiment.BdryWriter = 1;
Experiment.CpWriter = 1;
Experiment.doCpMaker = 1;

% Force reprocessing
Experiment.forceSmMaker = 0;
Experiment.forceFtMaker = 0; % Modificado para não forçar reprocessamento
Experiment.forceBdryMaker = 0; % Modificado para não forçar reprocessamento
Experiment.forceCpMaker = 0; % Modificado para não forçar reprocessamento

Experiment.verbose = 1;

% Threshold for saving images
Experiment.thres_plot = 0.75; % Limiar para salvar imagens

% Parameters

Experiment.grav.iterations = 50;%30, 50
Experiment.grav.minDistInfFactor = 0.02;%0.05, 0.02
Experiment.grav.gConst = 0.05;%0.05
Experiment.grav.colorFactor = 70;%20, 70
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

% Define measures and t-norms
Experiment.config.measure = {'power'};
Experiment.params.measure.power.q = [0.1]; % Usando q = 0.1, 0.2, 1
Experiment.params.Sigma = 2; % Define sigma for smoothing

Experiment.config.F = {'dCC', {'min','prod','lukasiewicz','hamacher','DP',...
                                'OB','OmM','ODiv','GM','HM','sine','CF','CL',...
                                'AVG','RS','GL','FBPC','FNA','FNA2','FIM','FIP'}, {}}; 
% Using 'dCC' with specified t-norms: 'lukasiewicz','hamacher','DP','OB', 'prod', 'min', 


% Define dissimilarity function
Experiment.params.dissimilarityFunction = 'restricted_dissimilarity_4'; %'sqrt_abs_abs_diff'; 'sqrt_abs_diff'; 'diff_square';'abs_diff'

% Window size
Experiment.tamW = [3 3];

% Additional parameters
Experiment.smoothingMethod = {'grav'}; % Options: 'gauss', 'grav'
Experiment.gauss.sigma = 2; % Sigma for Gaussian smoothing
Experiment.p = 0.35;
Experiment.map = gray(256);
Experiment.matching = 'ejBCM-F';
Experiment.matchingTolerance = 0.025;

% Measure parameters
Experiment.params.measure.tam = prod(Experiment.tamW) - 1;

% Prepare measure names
if ismember('power', Experiment.config.measure)
    mName = cell(1, length(Experiment.params.measure.power.q));
    for idxQ = 1:length(Experiment.params.measure.power.q)
        mName{1, idxQ} = ['power-' num2str(Experiment.params.measure.power.q(idxQ))];
    end
    idxPower = find(not(cellfun('isempty', strfind(Experiment.config.measure, 'power'))));
    Experiment.config.measure = [Experiment.config.measure(idxPower) Experiment.config.measure(1:end ~= idxPower)];
    Experiment.config.measureComplete = [mName Experiment.config.measure(1:end ~= idxPower)];
else
    Experiment.config.measureComplete = Experiment.config.measure;
end

% Initialize funcList as an empty cell array
Experiment.funcList = {};

% Build the function list
for idxChoquetType = 1:size(Experiment.config.F, 1)
    choquetType = Experiment.config.F{idxChoquetType, 1};

    % Convert choquetType to cell if necessary
    if ismember(choquetType, {'CTM', 'CC', 'dCC'})
        numTNorms = size(Experiment.config.F{idxChoquetType, 2}, 2);
        choquetTypeCell = repmat({choquetType}, [numTNorms, 1]);
        tNorms = Experiment.config.F{idxChoquetType, 2}';
        dashCells = repmat({'-'}, [numTNorms, 1]);
        Experiment.funcList = [Experiment.funcList; choquetTypeCell, tNorms, dashCells];
    else
        % Code for other Choquet types, if applicable
    end
end

% Number of expected results
Experiment.numRes = size(Experiment.config.F{1, 2}, 2) * length(Experiment.params.measure.power.q);



% Load the list of images to be processed
imagesList = dir(fullfile(Experiment.orgDir, ['*.' Experiment.orgImagesExt]));

fprintf('\n------\n All In One Maker (aioMaker)\n------\n');

% Image indices to process
imagesFrom = Experiment.imagesRange(1);
imagesTo = min(Experiment.imagesRange(2), length(imagesList));

% Initialize quantitativeResults
quantitativeResults = struct('images', []);

% Timing matters
totalTall = 0;
imgDone = 0;

for imgIdx = imagesFrom:imagesTo
    % Read image
    fullImageName = imagesList(imgIdx).name;
    rawImageName = regexprep(fullImageName, strcat('.', Experiment.orgImagesExt), '');
    imagePath = strcat(Experiment.orgDir, fullImageName);

    fprintf('\nStarting image %d (%s)...\n', imgIdx, rawImageName);

    reverseStr = '';
    totalT = 0;

    img = imread(imagePath);
    if size(img, 3) == 3
        img = rgb2gray(img);
    end
    img = double(img) ./ 255;

    % Smoothing parameters
    smoothingMethod = Experiment.smoothingMethod{1};
    config = num2str(Experiment.gauss.sigma);

    % **Create subdirectories for the image**
    imgSmDir = fullfile(Experiment.smDir, rawImageName);
    imgFeatImDir = fullfile(Experiment.featImDir, rawImageName);
    imgFeatImDirColor = fullfile(Experiment.featImDirColor, rawImageName);
    imgBdryDir = fullfile(Experiment.bdryDir, rawImageName);
    imgBdryPublishDir = fullfile(Experiment.bdryPublishDir, rawImageName);
    imgCpDir = fullfile(Experiment.cpDir, rawImageName);
    imgTablesDir = fullfile(Experiment.tablesDir, rawImageName); % Diretório para tabelas da imagem

    % Create directories if they don't exist
    dirsToCreateImg = {imgSmDir, imgFeatImDir, imgFeatImDirColor, imgBdryDir, imgBdryPublishDir, imgCpDir, imgTablesDir};
    for i = 1:length(dirsToCreateImg)
        if ~exist(dirsToCreateImg{i}, 'dir')
            mkdir(dirsToCreateImg{i});
        end
    end

    smFileName = sprintf('%s%s-%s-[%s].%s', Experiment.smPrefix, rawImageName, smoothingMethod, config, Experiment.imageExt);
    smFilePath = fullfile(imgSmDir, smFileName);

    tic;
    if ~exist(smFilePath, 'file') || Experiment.forceSmMaker == 1
        % Apply smoothing
        if strcmp(smoothingMethod, 'gauss')
            smImage = imgaussfilt(img, Experiment.gauss.sigma);
        elseif strcmp(smoothingMethod, 'mshift')
            smImage = imSmoother(img, 'mshift');
        elseif strcmp(smoothingMethod,'grav')
            [smImage, ~] = gravitationalSmoothing(img,Experiment.grav.iterations,Experiment.grav);
        else
            error('Wrong smoothing method %s at smMaker.', smoothingMethod);
        end

        if Experiment.SmWriter
            imwrite(smImage, smFilePath);
        end
    else
        smImage = double(imread(smFilePath));
        if max(smImage(:)) > 1.001
            smImage = smImage ./ 255;
        end
    end
    tSmoo = toc;

    % Load ground truth
    gtPath = fullfile(Experiment.gtBnDir, [rawImageName '.' Experiment.dataExt]);
    if exist(gtPath, 'file')
        gtData = load(gtPath);
        gtImages = gtData.groundTruth;
    else
        warning('Ground truth not found for %s.', rawImageName);
        gtImages = [];
    end

    idxRes = 1;

    % Initialize imgResults for this image
    imgResults = struct();
    imgResults.name = rawImageName;
    imgResults.results = [];

    for idxFunc = 1:size(Experiment.funcList, 1)
        choquetType = Experiment.funcList{idxFunc, 1};
        F = Experiment.funcList{idxFunc, 2}; % t-norm ('prod', 'min', 'lukasiewicz')

        for idxMeasure = 1:length(Experiment.config.measureComplete)
            measureType = Experiment.config.measureComplete{idxMeasure};
            qValue = Experiment.params.measure.power.q(idxMeasure);

            % Compute weights
            mW = powerMeasure(Experiment.params.measure.tam + 1, qValue)';

            % Definir nomes de arquivos
            combinationName = sprintf('%s-%s-%s-%s-%s-%s-%s', measureType, choquetType, F, num2str(qValue),smoothingMethod,Experiment.params.dissimilarityFunction,'NoInv');
            ftFileName = sprintf('%s%s.%s', Experiment.ftPrefix, combinationName, Experiment.imageExt);
            bdryFileName = sprintf('%s%s.%s', Experiment.bdryPrefix, combinationName, Experiment.imageExt);
            cpFileName = sprintf('%s%s.%s', Experiment.cpPrefix, combinationName, Experiment.dataExt);
            tableFileName = sprintf('results-%s.mat', combinationName); % Nome do arquivo .mat com resultados parciais

            ftImgFilePath = fullfile(imgFeatImDir, ftFileName);
            ftImgColorFilePath = fullfile(imgFeatImDirColor, ftFileName);
            bdryImgFilePath = fullfile(imgBdryDir, bdryFileName);
            bdryImgPublishFilePath = fullfile(imgBdryPublishDir, bdryFileName);
            cpDataFilePath = fullfile(imgCpDir, cpFileName);
            tableDataFilePath = fullfile(imgTablesDir, tableFileName);

            % Verify if partial results already exist
            if exist(tableDataFilePath, 'file') && Experiment.forceFtMaker == 0
                % Load partial results
                load(tableDataFilePath, 'resultEntry');
                bestResidual = [resultEntry.precision, resultEntry.recall, resultEntry.Fmeasure];
            
                % Set timing variables to zero (or you can measure loading time if preferred)
                tFeat = 0;
                tBdry = 0;
                tCp = 0;
            else
                % Feature extraction
                tic;
                imgFeat = dCC(smImage, Experiment.tamW, F, @powerMeasure, Experiment.params);
            
                if max(imgFeat(:)) > 0
                    imgFeat = imgFeat ./ max(imgFeat(:));
                end
                tFeat = toc;
            
                % Boundary detection
                tic;
                [~, imgBdry] = getBoundaries(imgFeat, Experiment.p);
                tBdry = toc;
            
                % Comparison with ground truth
                tic;
                if Experiment.doCpMaker == 1
                    imgBdryBin = logical((imgBdry) ./ 255);%logical((255 - imgBdry) ./ 255);
                    res = ComparisonResiduals(Experiment.matching, imgBdryBin, gtImages, Experiment.matchingTolerance);
                else
                    res = [];
                end
                tCp = toc;
            
                % Extract best residuals
                if exist('res', 'var') && ~isempty(res)
                    residuals = sortrows(res, size(res, 2), 'descend');
                    bestResidual = residuals(1, :);
                else
                    bestResidual = [NaN, NaN, NaN];
                end
            
                % Store quantitative results
                resultEntry = struct();
                resultEntry.choquetType = choquetType;
                resultEntry.tnorm = F;
                resultEntry.measureName = measureType;
                resultEntry.qValue = qValue;
                resultEntry.precision = bestResidual(1);
                resultEntry.recall = bestResidual(2);
                resultEntry.Fmeasure = bestResidual(3);
            
                % Save partial results
                save(tableDataFilePath, 'resultEntry');
            
                % Decide whether to save images based on thres_plot
                if resultEntry.Fmeasure >= Experiment.thres_plot
                    % Save images
                    if Experiment.FtWriter
                        imwrite(imgFeat, ftImgFilePath);
                        imwrite(ind2rgb(gray2ind(imgFeat .^ 0.65, 256), parula(256)), ftImgColorFilePath);
                    end
                    if Experiment.BdryWriter
                        imwrite(255 - imgBdry, bdryImgFilePath);
                        imwrite(255 - imgBdry, bdryImgPublishFilePath);
                    end
                    if Experiment.CpWriter
                        save(cpDataFilePath, 'res');
                    end
                end
            end
            
            % Add resultEntry to imgResults
            imgResults.results = [imgResults.results; resultEntry];
            
            % Update total time
            thisT = tSmoo + tFeat + tBdry + tCp;
            totalT = totalT + thisT;
            
            % Display progress
            if Experiment.verbose == 1
                fprintf('\tProcess %d / %d, F-measure = %.4f\n', idxRes, Experiment.numRes, bestResidual(3));
            end


            idxRes = idxRes + 1;
        end
    end

    totalTall = totalTall + totalT;
    imgDone = imgDone + 1;

    % Add imgResults to quantitativeResults
    quantitativeResults.images = [quantitativeResults.images; imgResults];
end

% Save the quantitative results
% Criar o caminho do arquivo MAT com o nome do método de suavização
smoothingMethod = Experiment.smoothingMethod{1};
resultsFileName = sprintf('%s_%s_quantitativeResults.mat', smoothingMethod, Experiment.params.dissimilarityFunction);
resultsFilePath = fullfile(Experiment.researchDataDir, resultsFileName);
save(resultsFilePath, 'quantitativeResults');

% **Save results in CSV with Brazilian formatting**
% Convert the results to a table
resultsTable = [];
for i = 1:length(quantitativeResults.images)
    imgName = quantitativeResults.images(i).name;
    imgResults = quantitativeResults.images(i).results;
    for j = 1:length(imgResults)
        result = imgResults(j);
        resultsTable = [resultsTable; {imgName, result.choquetType, result.tnorm, result.measureName, result.qValue, result.precision, result.recall, result.Fmeasure}];
    end
end

% Create a table
resultsTable = cell2table(resultsTable, 'VariableNames', {'Image', 'ChoquetType', 'Tnorm', 'MeasureName', 'QValue', 'Precision', 'Recall', 'Fmeasure'});

% Format numbers and replace dot with comma
resultsTable.Precision = strrep(compose('%.4f', resultsTable.Precision), '.', ',');
resultsTable.Recall = strrep(compose('%.4f', resultsTable.Recall), '.', ',');
resultsTable.Fmeasure = strrep(compose('%.4f', resultsTable.Fmeasure), '.', ',');
resultsTable.QValue = strrep(compose('%.2f', resultsTable.QValue), '.', ',');


% Write table to CSV with semicolon delimiter
csvFileName = sprintf('%s_%s_quantitativeResults.csv', smoothingMethod,Experiment.params.dissimilarityFunction);
csvFilePath = fullfile(Experiment.researchDataDir, csvFileName);
writetable(resultsTable, csvFilePath, 'Delimiter', ';', 'FileType', 'text', 'QuoteStrings', true);

% Message of completion
fprintf('Experiment completed. Quantitative results saved in %s and %s\n', resultsFilePath, csvFilePath);
