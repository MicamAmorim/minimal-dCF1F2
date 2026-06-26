% ensembleClassic.m
% Script to perform ensemble edge detection using classic methods and aggregate the results

clear;
clc;

% Set up paths and experiment configurations
setup;  % Assuming you have a setup.m script
OS_MODE = 'win';  % 'win', 'linux', 'mac'
infoMaker;  % Load experiment configurations

% Add necessary paths (adjust these paths as needed)
addpath(genpath('./external/'));
addpath(genpath('../../kitt/boundaryImageComparison'));
addpath(genpath('../../kitt/generalImageProcessing'));

%% Experiment Configuration

% Directories
Experiment.orgDir = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test/';
Experiment.gtBnDir = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';
Experiment.outputDir = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/ensembleClassic/';
if ~exist(Experiment.outputDir, 'dir')
    mkdir(Experiment.outputDir);
end

% List of images
imagesList = getFileList(Experiment.orgDir, '*', Experiment.orgImagesExt);

% Edge detectors to use
edgeDetectors = {
    'canny',        {2.25};               % Canny with sigma = 2.25
    'fuzzyM',       {'T_nM', 'I_KD', 'SS'};  % Fuzzy Morphology with specified parameters
    'ged',          {'S_M', 3, 'global'};    % Gradient Edge Detection
};

% Smoothing parameters
smoothingMethod = 'gauss';
smoothingSigma = 2;  % Adjust sigma as needed

% T-norms and aggregation functions
T_norms = {'min', 'prod', 'lukasiewicz', 'hamacher', 'DP', ...
           'OB', 'OmM', 'ODiv', 'GM', 'HM', 'sine', ...
           'CF', 'CL', 'AVG', 'RS', 'GL', ...
           'FBPC', 'FNA', 'FNA2', 'FIM', 'FIP'};

% Measures
powerMeasures = 0.1:0.1:1;

% Aggregation functions (including the new ones)
aggregationFunctions = {'CTM', 'CC', 'D-XC', 'D-XCE', 'D-F', 'D-XCF1F2', 'D-CF1F2'};

% Dissimilarity function
dissimilarityFunction = 'abs_diff';

% Color aggregation methods
colorAggregations = {'SqSum', 'max', 'mean', 'stack'};  % 'stack' means no aggregation, channels are stacked
colorAggMethod = 'SqSum';  % Choose one from the list above

% Output tables
results_table = table();
detector_table = table();

% Initialize progress bar
totalImages = length(imagesList);
progressBar = waitbar(0, 'Processing images...');

%% Main Loop Over Images
for idxImage = 1:2%totalImages
    % Update progress bar
    waitbar(idxImage / totalImages, progressBar, sprintf('Processing image %d of %d...', idxImage, totalImages));
    
    % Get image name and paths
    imageName = imagesList{idxImage};
    rawImageName = regexprep(imageName, strcat('.', Experiment.orgImagesExt), '');
    imagePath = fullfile(Experiment.orgDir, imageName);
    gtImagePath = fullfile(Experiment.gtBnDir, [rawImageName, '.mat']);
    
    % Create output directories for this image
    imageOutputDir = fullfile(Experiment.outputDir, rawImageName);
    if ~exist(imageOutputDir, 'dir')
        mkdir(imageOutputDir);
    end
    
    % Create metrics directory
    metricsDir = fullfile(imageOutputDir, 'metrics');
    if ~exist(metricsDir, 'dir')
        mkdir(metricsDir);
    end
    
    % Check if ground truth exists
    if ~exist(gtImagePath, 'file')
        fprintf('Ground truth not found for image %s. Skipping...\n', rawImageName);
        continue;
    end
    
    % Load ground truth
    gtData = load(gtImagePath);
    gtImages = gtData.groundTruth;
    
    % Check if smoothed image exists, else compute and save
    smImagePath = fullfile(imageOutputDir, 'smoothed.mat');
    if exist(smImagePath, 'file')
        load(smImagePath, 'smImage');
    else
        % Load image
        img = imread(imagePath);
        img = im2double(img);
        
        % Apply smoothing to each channel if RGB
        if size(img, 3) == 3
            smImage = zeros(size(img));
            for c = 1:3
                smImage(:,:,c) = imSmoother(img(:,:,c), smoothingMethod, smoothingSigma);
            end
        else
            smImage = imSmoother(img, smoothingMethod, smoothingSigma);
        end
        % Save smoothed image
        save(smImagePath, 'smImage');
    end
    
    % Initialize feature image stack
    featureStack = [];
    
    % Apply each edge detector
    for idxDetector = 1:size(edgeDetectors, 1)
        method = edgeDetectors{idxDetector, 1};
        params = edgeDetectors{idxDetector, 2};
        
        % Feature image path
        featImagePath = fullfile(imageOutputDir, [method, '_feat.mat']);
        
        % Check if feature image exists, else compute and save
        if exist(featImagePath, 'file')
            load(featImagePath, 'imgFeat');
        else
            % Apply edge detector
            switch method
                case 'canny'
                    % Apply to each channel if RGB
                    if size(smImage, 3) == 3
                        ft1 = canny(smImage(:,:,1), params{1});
                        ft2 = canny(smImage(:,:,2), params{1});
                        ft3 = canny(smImage(:,:,3), params{1});
                        % Aggregate RGB channels
                        imgFeat = aggregateRGB(ft1, ft2, ft3, colorAggMethod);
                    else
                        imgFeat = canny(smImage, params{1});
                    end
                case 'fuzzyM'
                    if size(smImage, 3) == 3
                        ft1 = FuzzyMorph(smImage(:,:,1), params{1}, params{2}, params{3});
                        ft2 = FuzzyMorph(smImage(:,:,2), params{1}, params{2}, params{3});
                        ft3 = FuzzyMorph(smImage(:,:,3), params{1}, params{2}, params{3});
                        imgFeat = aggregateRGB(ft1, ft2, ft3, colorAggMethod);
                    else
                        imgFeat = FuzzyMorph(smImage, params{1}, params{2}, params{3});
                    end
                case 'ged'
                    if size(smImage, 3) == 3
                        ft1 = AFDetection(smImage(:,:,1), params{1}, params{2}, params{3});
                        ft2 = AFDetection(smImage(:,:,2), params{1}, params{2}, params{3});
                        ft3 = AFDetection(smImage(:,:,3), params{1}, params{2}, params{3});
                        imgFeat = aggregateRGB(ft1, ft2, ft3, colorAggMethod);
                    else
                        imgFeat = AFDetection(smImage, params{1}, params{2}, params{3});
                    end
                otherwise
                    error('Unknown edge detector: %s', method);
            end
            
            % Normalize feature image
            imgFeat = imgFeat / max(imgFeat(:));
            
            % Save feature image
            save(featImagePath, 'imgFeat');
        end
        
        % Edge map path for individual detector
        detectorEdgeMapPath = fullfile(imageOutputDir, [method, '_edgeMap.mat']);
        
        % Check if edge map exists, else compute and save
        if exist(detectorEdgeMapPath, 'file')
            load(detectorEdgeMapPath, 'edgeMap');
        else
            [Sal, imBdry] = getBoundaries(imgFeat, inf);
            edgeMap = logical(imBdry / 255);
            save(detectorEdgeMapPath, 'edgeMap');
        end
        
        % Metrics path for individual detector
        detectorMetricsPath = fullfile(metricsDir, [method, '_metrics.mat']);
        
        % Check if metrics exist, else compute and save
        if exist(detectorMetricsPath, 'file')
            load(detectorMetricsPath, 'bestResidual');
        else
            % Compare with ground truth
            residuals = ComparisonResiduals('ejBCM-F', edgeMap, gtImages, 0.025);
            residuals = sortrows(residuals, size(residuals, 2), 'descend');
            bestResidual = residuals(1, :);
            % Save metrics
            save(detectorMetricsPath, 'bestResidual');
        end
        
        % Add results to the table
        detector_result_row = table({method}, {'N/A'}, {'N/A'}, {rawImageName}, bestResidual, ...
            'VariableNames', {'AggregationFunction', 'Tnorm', 'Power', 'ImageName', 'Residuals'});
        results_table = [results_table; detector_result_row];
        
        % Stack the feature images
        featureStack = cat(3, featureStack, imgFeat);
    end
    
    % Now, aggregate the feature images using different measures and t-norms
    for idxAggFunc = 1:length(aggregationFunctions)
        aggFunc = aggregationFunctions{idxAggFunc};
        for idxTNorm = 1:length(T_norms)
            Tn = T_norms{idxTNorm};
            for idxPower = 1:length(powerMeasures)
                q = powerMeasures(idxPower);
                
                % Aggregated image path
                aggImageDir = fullfile(imageOutputDir, 'aggregated', aggFunc, Tn, ['q_', num2str(q)]);
                if ~exist(aggImageDir, 'dir')
                    mkdir(aggImageDir);
                end
                aggImagePath = fullfile(aggImageDir, 'aggregated.mat');
                
                % Check if aggregated image exists, else compute and save
                if exist(aggImagePath, 'file')
                    load(aggImagePath, 'aggregatedImage');
                else
                    % Calculate measure weights
                    N = size(featureStack, 3);
                    measureWeights = powerMeasure(N, q);
                    measureWeights = permute(measureWeights, [1 3 2]);  % Ensure correct orientation
                    
                    % Sort feature stack
                    imgPwinOrd = sort(featureStack, 3, 'ascend');
                    
                    % Additional parameters for some integrals
                    Tn1 = Tn;  % For integrals requiring two t-norms
                    Tn2 = 'AVG';  % Second t-norm can be configured
                    
                    % Aggregate using specified function
                    switch aggFunc
                        % Include all specified integrals
                        case 'CTM'
                            aggregatedImage = imgPwinOrd(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd(:,:,2:N)-imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn), 3);
                        case 'CC'
                            aggregatedImage = min(1, imgPwinOrd(:,:,1) + sum(Fagg(imgPwinOrd(:,:,2:N), measureWeights(:,:,2:end), Tn) - Fagg(imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn), 3));
                        case 'D-XC'
                            aggregatedImage = imgPwinOrd(:,:,1) + sum(Fagg(Diss(0, measureWeights(:,:,2:end), dissimilarityFunction), Diss(imgPwinOrd(:,:,2:N), imgPwinOrd(:,:,1:N-1), dissimilarityFunction), Tn), 3);
                        case 'D-XCE'
                            aggregatedImage = imgPwinOrd(:,:,1) + sum(Diss(Fagg(imgPwinOrd(:,:,2:N), measureWeights(:,:,2:end), Tn), Fagg(imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn), dissimilarityFunction), 3);
                        case 'D-F'
                            aggregatedImage = imgPwinOrd(:,:,1) + sum(Fagg(Diss(imgPwinOrd(:,:,2:N), imgPwinOrd(:,:,1:N-1), dissimilarityFunction), measureWeights(:,:,2:end), Tn), 3);
                        case 'D-XCF1F2'
                            aggregatedImage = imgPwinOrd(:,:,1) + sum(Diss(Fagg(imgPwinOrd(:,:,2:N), measureWeights(:,:,2:end), Tn1), Fagg(imgPwinOrd(:,:,1:N-1), measureWeights(:,:,2:end), Tn2), dissimilarityFunction), 3);
                        case 'D-CF1F2'
                            aggregatedImage = imgPwinOrd(:,:,1) + sum(Fagg(Diss(imgPwinOrd(:,:,2:N), imgPwinOrd(:,:,1:N-1), dissimilarityFunction), measureWeights(:,:,2:end), Tn), 3);
                        otherwise
                            error('Unknown aggregation function: %s', aggFunc);
                    end
                    
                    % Normalize aggregated image
                    aggregatedImage = aggregatedImage / max(aggregatedImage(:));
                    
                    % Save aggregated image
                    save(aggImagePath, 'aggregatedImage');
                end
                
                % Edge map path
                edgeMapPath = fullfile(aggImageDir, 'edgeMap.mat');
                
                % Check if edge map exists, else compute and save
                if exist(edgeMapPath, 'file')
                    load(edgeMapPath, 'edgeMap');
                else
                    % Perform Non-Max Suppression and Hysteresis to get edge map
                    [Sal, imBdry] = getBoundaries(aggregatedImage, inf);
                    edgeMap = logical(imBdry / 255);
                    
                    % Save edge map
                    save(edgeMapPath, 'edgeMap');
                end
                
                % Metrics path for aggregated result
                aggMetricsPath = fullfile(metricsDir, [aggFunc, '_', Tn, '_q_', num2str(q), '_metrics.mat']);
                
                % Check if metrics exist, else compute and save
                if exist(aggMetricsPath, 'file')
                    load(aggMetricsPath, 'bestResidual');
                else
                    % Compare with ground truth
                    residuals = ComparisonResiduals('ejBCM-F', edgeMap, gtImages, 0.025);
                    residuals = sortrows(residuals, size(residuals, 2), 'descend');
                    bestResidual = residuals(1, :);
                    % Save metrics
                    save(aggMetricsPath, 'bestResidual');
                end
                
                % Save results to table
                result_row = table({aggFunc}, {Tn}, q, {rawImageName}, bestResidual, ...
                    'VariableNames', {'AggregationFunction', 'Tnorm', 'Power', 'ImageName', 'Residuals'});
                results_table = [results_table; result_row];
            end
        end
    end
end

% Close progress bar
close(progressBar);

% Save results table
resultsTablePath = fullfile(Experiment.outputDir, 'results_table.mat');
save(resultsTablePath, 'results_table');

% Display completion message
fprintf('Processing completed. Results saved to %s\n', resultsTablePath);

%% Function to aggregate RGB channels
function imgFeat = aggregateRGB(ft1, ft2, ft3, method)
    switch method
        case 'SqSum'
            imgFeat = sqrt(ft1.^2 + ft2.^2 + ft3.^2);
        case 'max'
            imgFeat = max(cat(3, ft1, ft2, ft3), [], 3);
        case 'mean'
            imgFeat = mean(cat(3, ft1, ft2, ft3), 3);
        case 'stack'
            % Normalize individual channels
            ft1 = ft1 / max(ft1(:));
            ft2 = ft2 / max(ft2(:));
            ft3 = ft3 / max(ft3(:));
            % Stack the channels
            imgFeat = cat(3, ft1, ft2, ft3);
        otherwise
            error('Unknown RGB aggregation method: %s', method);
    end
end
