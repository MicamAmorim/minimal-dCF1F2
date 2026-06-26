% Clear the Experiment structure
clear Experiment;

% Define the root folder based on OS_MODE
% (Assuming OS_MODE is defined elsewhere in your code)
if (strcmp(OS_MODE,'linux'))
    ROOT_FOLDER='/home/lab/';
    if (~exist(ROOT_FOLDER,'dir'))
        ROOT_FOLDER='/home/lab/';
    end
elseif (strcmp(OS_MODE,'cluster'))
    ROOT_FOLDER='/home/lab/';
elseif (strcmp(OS_MODE,'mac'))
    ROOT_FOLDER='/Users/lab/Research/';
elseif(strcmp(OS_MODE,'win') || strcmp(OS_MODE,'windows'))
    ROOT_FOLDER='D:/EdgeDetection_Agg/';
else
    error('Error at infoMaker.m> Unknown OS_MODE [%s]\n',OS_MODE);
end

% Set Experiment parameters
Experiment.set='test';
Experiment.experimentName = 'dCCExperiment';
Experiment.databaseName = 'BSDS5full';

% Set paths based on databaseName
if (strcmp(Experiment.databaseName,'BSDS5full'))
    Experiment.orgDir=[ROOT_FOLDER 'dataset/images/' Experiment.set '/']; % Grayscale images
    Experiment.gtBnDir=[ROOT_FOLDER 'dataset/ground_truth/' Experiment.set '/']; % Ground truth
    Experiment.researchDataDir=[ROOT_FOLDER 'ResearchData/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];
    Experiment.publishDataDir=[ROOT_FOLDER 'Publishing/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];
    Experiment.imagesRange = [1 200];
    Experiment.cpCollecterRange = [1 200];
else
    error('Wrong Experiment.databaseName at infoMaker.m');
end

% Create necessary directories if they don't exist
Experiment.smDir=[Experiment.researchDataDir 'sm/'];
Experiment.featImDir = [Experiment.researchDataDir 'featIm/'];
Experiment.featImDirColor = [Experiment.publishDataDir 'featIm/'];
Experiment.bdryDir = [Experiment.researchDataDir 'bn/'];
Experiment.bdryPublishDir = [Experiment.publishDataDir 'bn/'];
Experiment.cpDir = [Experiment.researchDataDir 'cp/'];
Experiment.texDir = [Experiment.researchDataDir 'plots/'];

if (~exist(Experiment.smDir,'dir'))
    mkdir(Experiment.smDir);
end
if (~exist(Experiment.featImDir,'dir'))
    mkdir(Experiment.featImDir);
end
if (~exist(Experiment.bdryDir,'dir'))
    mkdir(Experiment.bdryDir);
end
if (~exist(Experiment.cpDir,'dir'))
    mkdir(Experiment.cpDir);
end
if (~exist(Experiment.texDir,'dir'))
    mkdir(Experiment.texDir);
end

% File profiling
Experiment.smPrefix='sm-';% Smoothing
Experiment.ftPrefix='ft-';% Feature image
Experiment.bdryPrefix='bdry-';% Boundary image
Experiment.cpPrefix='cp-';% Comparison

Experiment.imageExt='png';
Experiment.orgPrefix='jpg';
Experiment.bnPrefix='bn';
Experiment.cpPrefix='cp';
Experiment.orgImagesExt='jpg';
Experiment.dataExt='mat';

% Flags to decide whether to generate images
Experiment.SmWriter=1;
Experiment.FtWriter=1;
Experiment.BdryWriter=1;
Experiment.CpWriter=1;

% Force writing
Experiment.forceSmMaker=0;
Experiment.forceFtMaker=1;
Experiment.forceBdryMaker=1;
Experiment.forceCpMaker=1;

Experiment.doCpMaker=0;

Experiment.verbose=0;

% Set measure to 'power'
Experiment.config.measure = {'power'};

% Configuration of the experiment
% Set the aggregation function to 'dCC' with t-norms 'prod', 'min', 'max'
Experiment.config.F = {'dCC', {'prod', 'min', 'lukasiewicz'}, {}};

% Set the dissimilarity function (use only one)
Experiment.params.dissimilarityFunction = 'abs_diff';

% Set window size
Experiment.tamW = [3 3];

% Set parameters for the measure
Experiment.params.measure.tam = prod(Experiment.tamW) - 1;
% Exponents (using only one value)
Experiment.params.measure.power.q = [1];

% Prepare the measure names
if (ismember('power', Experiment.config.measure))
    for idxQ = 1:length(Experiment.params.measure.power.q)
        mName{1, idxQ} = ['power-' num2str(Experiment.params.measure.power.q(idxQ))];
    end

    idxPower = find(not(cellfun('isempty', strfind(Experiment.config.measure, 'power'))));

    Experiment.config.measure = [Experiment.config.measure(idxPower) Experiment.config.measure(1:end ~= idxPower)];
    Experiment.config.measureComplete = [mName Experiment.config.measure(1:end ~= idxPower)];
else
    Experiment.config.measureComplete = Experiment.config.measure;
end

% Build the function list
Experiment.funcList = [];
for idxChoquetType = 1:size(Experiment.config.F, 1)

    choquetType = Experiment.config.F{idxChoquetType, 1};

    % Include 'dCC' in the list of functions that require one t-norm
    if (ismember(choquetType, {'CTM', 'CC', 'dCC'}))
        Experiment.funcList = [Experiment.funcList; repmat(choquetType, [size(Experiment.config.F{idxChoquetType, 2}, 2), 1]), Experiment.config.F{idxChoquetType, 2}', repmat({'-'}, [size(Experiment.config.F{idxChoquetType, 2}, 2), 1])];
    else
        F1unique = Experiment.config.F{idxChoquetType, 2};
        F2unique = Experiment.config.F{idxChoquetType, 3};
        nPairs = combvec(1:size(F1unique, 2), 1:size(F2unique, 2));
        F1 = F1unique(nPairs(1, :));
        F2 = F2unique(nPairs(2, :));

        Experiment.funcList = [Experiment.funcList; repmat(choquetType, [size(F1, 2), 1]), F1', F2'];
    end
end

% Calculate the number of results
Experiment.numRes = size(Experiment.config.F{1, 2}, 2) * length(Experiment.params.measure.power.q);

% Parameters for smoothing (if needed)
Experiment.smoothingMethod = {'grav'}; % Options: 'gauss', 'grav'
Experiment.gauss.sigma = [2]; % Sigma value for Gaussian smoothing

% Gravitational smoothing parameters (if using 'grav' method)
Experiment.grav.iterations = 50; % Number of iterations
Experiment.grav.minDistInfFactor = 0.02;
Experiment.grav.gConst = 0.05;
Experiment.grav.colorFactor = 70;
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

Experiment.p = 0.35;

Experiment.map = gray(256);

Experiment.matching = 'ejBCM-F';
Experiment.matchingTolerance = 0.025;

% Color map for difference visualization
Experiment.dtDiffColorMap = createColorMap([0.9, 0.9, 0.9],...
                                           [0.14, 0.12, 0.1],...
                                           [0.92, 0.37, 0],...
                                           256);

% Begin the experiment
% Load the list of images to process
imageFiles = dir(fullfile(Experiment.orgDir, ['*.' Experiment.orgImagesExt]));

% Initialize results storage
quantitativeResults = [];
qualitativeResults = {};

% Loop through each image in the range
for imgIdx = Experiment.imagesRange(1):Experiment.imagesRange(2)
    if imgIdx > length(imageFiles)
        break;
    end
    
    % Load the image
    imgName = imageFiles(imgIdx).name;
    imgPath = fullfile(Experiment.orgDir, imgName);
    img = imread(imgPath);
    
    % Convert to grayscale if necessary
    if size(img, 3) == 3
        img = rgb2gray(img);
    end
    
    % Initialize a structure to store results for this image
    imgResults = struct();
    imgResults.name = imgName;
    imgResults.results = [];
    
    % Loop through each function in funcList
    for idxFunc = 1:size(Experiment.funcList, 1)
        choquetType = Experiment.funcList{idxFunc, 1};
        F = Experiment.funcList{idxFunc, 2}; % t-norm ('prod', 'min', 'lukasiewicz')
        % Second function is not used in 'dCC', so we ignore it
        
        % Loop through each measure
        for idxMeasure = 1:length(Experiment.config.measureComplete)
            measureName = Experiment.config.measureComplete{idxMeasure};
            % Extract q value from measureName if needed
            qValue = Experiment.params.measure.power.q(idxMeasure);
            
            % Set the measure parameters
            Experiment.params.measure.power.q = qValue;
            
            % Set the dissimilarity function
            dissimilarityFunction = Experiment.params.dissimilarityFunction;
            Experiment.params.dissimilarityFunction = dissimilarityFunction;
            
            % Call the dCC function (you need to have this function implemented)
            % For example:
            % imgFeat = dCC(img, Experiment.tamW, F, @powerMeasure, Experiment.params);
            
            % Since the dCC function may require additional parameters, ensure they are provided
            % Example function call:
            imgFeat = dCC(img, Experiment.tamW, F, @powerMeasure, Experiment.params);
            
            % Save the edge map result (qualitative result)
            edgeMapPath = fullfile(Experiment.bdryDir, [imgName(1:end-4) '_' choquetType '_' F '_' measureName '.png']);
            imwrite(imgFeat, edgeMapPath);
            
            % Store the qualitative result path
            qualitativeResults{end+1} = edgeMapPath;
            
            % Evaluate the edge map against ground truth to get quantitative results
            % (Assuming you have a function to compute evaluation metrics, e.g., F-measure)
            % Example:
            % gtPath = fullfile(Experiment.gtBnDir, [imgName(1:end-4) '.mat']);
            % [precision, recall, fMeasure] = evaluateEdgeMap(imgFeat, gtPath, Experiment.matchingTolerance);
            
            % For illustration, let's assume we have the following function:
            % [bestF, bestThreshold] = computeBestFMeasure(imgFeat, gtPath);
            
            % Compute the quantitative metric (e.g., F-measure)
            % [bestF, bestThreshold] = computeBestFMeasure(imgFeat, gtPath);
            % For the purpose of this example, let's assume some dummy values:
            bestF = rand(); % Replace with actual computation
            bestThreshold = rand(); % Replace with actual computation
            
            % Store the quantitative results
            resultEntry = struct();
            resultEntry.choquetType = choquetType;
            resultEntry.tnorm = F;
            resultEntry.measureName = measureName;
            resultEntry.bestF = bestF;
            resultEntry.bestThreshold = bestThreshold;
            
            imgResults.results = [imgResults.results; resultEntry];
        end
    end
    
    % Append results for this image to the overall results
    quantitativeResults = [quantitativeResults; imgResults];
end

% Save the quantitative results to a MAT file
resultsFilePath = fullfile(Experiment.researchDataDir, 'quantitativeResults.mat');
save(resultsFilePath, 'quantitativeResults');

% Save the list of qualitative result paths to a MAT file
qualResultsFilePath = fullfile(Experiment.researchDataDir, 'qualitativeResults.mat');
save(qualResultsFilePath, 'qualitativeResults');

% Display a message indicating that the experiment is complete
fprintf('Experiment completed. Quantitative results saved to %s\n', resultsFilePath);
