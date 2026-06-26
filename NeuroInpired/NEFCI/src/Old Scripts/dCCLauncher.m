%% runExperiment.m
% Launcher to execute the experiment with the 'dCC' function using t-norms 'prod', 'min', and 'lukasiewicz'.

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
    ROOT_FOLDER = 'D:/EdgeDetection_Agg/Ensemble-Agg-ED/';
else
    error('Unknown OS_MODE [%s]', OS_MODE);
end

% Define experiment parameters
Experiment.set = 'test';
Experiment.experimentName = 'dCCExperiment';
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

% Define image ranges (adjust as needed)
Experiment.imagesRange = [1 1];

% Create necessary directories
dirsToCreate = {Experiment.researchDataDir, Experiment.publishDataDir, Experiment.smDir, ...
                Experiment.featImDir, Experiment.featImDirColor, Experiment.bdryDir, ...
                Experiment.bdryPublishDir, Experiment.cpDir, Experiment.plotsDir};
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
Experiment.forceFtMaker = 1;
Experiment.forceBdryMaker = 1;
Experiment.forceCpMaker = 1;

Experiment.verbose = 1;

% Define measures and t-norms
Experiment.config.measure = {'power'};
Experiment.params.measure.power.q = [0.1 0.2 1]; % Using q = 1
Experiment.params.Sigma = 2; % Define sigma for smoothing

Experiment.config.F = {'dCC', {'prod', 'min', 'lukasiewicz'}, {}}; % Using 'dCC' with specified t-norms

% Define dissimilarity function
Experiment.params.dissimilarityFunction = 'sqrt_abs_abs_diff';

% Window size
Experiment.tamW = [3 3];

% Measure parameters
Experiment.params.measure.tam = prod(Experiment.tamW) - 1;

% Prepare measure names
if ismember('power', Experiment.config.measure)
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

% Additional parameters
Experiment.smoothingMethod = {'gauss'}; % Options: 'gauss', 'grav'
Experiment.gauss.sigma = 2; % Sigma for Gaussian smoothing
Experiment.p = 0.35;
Experiment.map = gray(256);
Experiment.matching = 'ejBCM-F';
Experiment.matchingTolerance = 0.025;

% Load the list of images to be processed
imagesList = dir(fullfile(Experiment.orgDir, ['*.' Experiment.orgImagesExt]));

fprintf('\n------\n All In One Maker (aioMaker)\n------\n');

% Image indices to process
imagesFrom = Experiment.imagesRange(1);
imagesTo = min(Experiment.imagesRange(2), length(imagesList));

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

    smFileName = sprintf('%s%s-%s-[%s].%s', Experiment.smPrefix, rawImageName, smoothingMethod, config, Experiment.imageExt);
    smFilePath = fullfile(Experiment.smDir, smFileName);

    if Experiment.SmWriter && ~exist(Experiment.smDir, 'dir')
        mkdir(Experiment.smDir);
    end

    tic;
    if ~exist(smFilePath, 'file') || Experiment.forceSmMaker == 1
        % Apply smoothing
        if strcmp(smoothingMethod, 'gauss')
            smImage = imgaussfilt(img, Experiment.gauss.sigma);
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

    for idxFunc = 1:size(Experiment.funcList, 1)
        choquetType = Experiment.funcList{idxFunc, 1};
        F = Experiment.funcList{idxFunc, 2}; % t-norm ('prod', 'min', 'lukasiewicz')
        measureType = Experiment.config.measureComplete{1};
        qValue = Experiment.params.measure.power.q(1);

        % Compute weights
        mW = powerMeasure(Experiment.params.measure.tam + 1, qValue)';

        ftFileName = sprintf('%s%s-%s-[%s]-%s-%s-F-%s.%s', Experiment.ftPrefix, rawImageName, smoothingMethod, config, measureType, choquetType, F, Experiment.imageExt);
        bdryFileName = sprintf('%s%s-%s-[%s]-%s-%s-F-%s.%s', Experiment.bdryPrefix, rawImageName, smoothingMethod, config, measureType, choquetType, F, Experiment.imageExt);
        cpFileName = sprintf('%s%s-%s-[%s]-%s-%s-F-%s.%s', Experiment.cpPrefix, rawImageName, smoothingMethod, config, measureType, choquetType, F, Experiment.dataExt);

        ftImgFilePath = fullfile(Experiment.featImDir, ftFileName);
        ftImgColorFilePath = fullfile(Experiment.featImDirColor, ftFileName);
        bdryImgFilePath = fullfile(Experiment.bdryDir, bdryFileName);
        bdryImgPublishFilePath = fullfile(Experiment.bdryPublishDir, bdryFileName);
        cpDataFilePath = fullfile(Experiment.cpDir, cpFileName);

        % Create directories if they don't exist
        if ~exist(Experiment.featImDir, 'dir')
            mkdir(Experiment.featImDir);
        end
        if ~exist(Experiment.featImDirColor, 'dir')
            mkdir(Experiment.featImDirColor);
        end
        if ~exist(Experiment.bdryDir, 'dir')
            mkdir(Experiment.bdryDir);
        end
        if ~exist(Experiment.bdryPublishDir, 'dir')
            mkdir(Experiment.bdryPublishDir);
        end
        if ~exist(Experiment.cpDir, 'dir')
            mkdir(Experiment.cpDir);
        end

        % Feature extraction
        tic;
        if ~exist(ftImgFilePath, 'file') || Experiment.forceFtMaker == 1
            imgFeat = dCC(smImage, Experiment.tamW, F, @powerMeasure, Experiment.params);

            if max(imgFeat(:)) > 0
                imgFeat = imgFeat ./ max(imgFeat(:));
            end

            if Experiment.FtWriter
                imwrite(imgFeat, ftImgFilePath);
                imwrite(ind2rgb(gray2ind(imgFeat .^ 0.65, 256), parula(256)), ftImgColorFilePath);
            end
        else
            imgFeat = imread(ftImgFilePath);
            imgFeat = double(imgFeat) ./ 255;
        end
        tFeat = toc;

        % Boundary detection
        tic;
        if ~exist(bdryImgFilePath, 'file') || Experiment.forceBdryMaker == 1
            [~, imgBdry] = getBoundaries(imgFeat, Experiment.p);

            if Experiment.BdryWriter
                imwrite(255 - imgBdry, bdryImgFilePath);
                imwrite(255 - imgBdry, bdryImgPublishFilePath);
            end
        else
            imgBdry = imread(bdryImgFilePath);
        end
        tBdry = toc;

        % Comparison with ground truth
        tic;
        if Experiment.doCpMaker == 1
            if ~exist(cpDataFilePath, 'file') || Experiment.forceCpMaker == 1
                imgBdryBin = logical((255 - imgBdry) ./ 255);
                res = ComparisonResiduals(Experiment.matching, imgBdryBin, gtImages, Experiment.matchingTolerance);
                save(cpDataFilePath, 'res');
            else
                data = load(cpDataFilePath);
                res = data.res;
            end
        end
        tCp = toc;

        % Update total time
        thisT = tSmoo + tFeat + tBdry + tCp;
        totalT = totalT + thisT;

        if Experiment.verbose == 1
            fprintf('\tProcess %d / %d, tSmoo = %.2f s, tFeat = %.2f s, tBdry = %.2f s, tCp = %.2f s (est. %s)\n', ...
                idxRes, Experiment.numRes, tSmoo, tFeat, tBdry, tCp, timeToName(thisT * (Experiment.numRes - idxRes)));
        end

        idxRes = idxRes + 1;
    end

    totalTall = totalTall + totalT;
    imgDone = imgDone + 1;

    if Experiment.verbose == 1
        fprintf('\tDone (%s) (est. %s)\n', timeToName(totalT), timeToName((totalTall / imgDone) * (imagesTo - imagesFrom - imgDone + 1)));
    else
        fprintf('\tDone (%s)\n', timeToName(totalT));
    end
end

% Save the quantitative results
resultsFilePath = fullfile(Experiment.researchDataDir, 'quantitativeResults.mat');
save(resultsFilePath, 'quantitativeResults');

% Message of completion
fprintf('Experiment completed. Quantitative results saved in %s\n', resultsFilePath);
