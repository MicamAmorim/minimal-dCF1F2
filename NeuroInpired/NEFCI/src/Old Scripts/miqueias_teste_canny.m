%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% ENVIRONMENT SET UP
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
path(path,KITT_COMP_MEASURES_PATH);
KITT_IMP_PATH = '../../kitt/generalImageProcessing';
path(path,KITT_IMP_PATH);

EXTERNAL_PATH = './external/';
path(path,EXTERNAL_PATH);


% chama imagem
% chama GT

img = imread("D:/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test/5096.jpg");
% Convert to grayscale if necessary
    if size(img, 3) == 3
        img = rgb2gray(img);
    end
ground_truth_images_folder = "D:/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/5096.mat";

gtImage = load(fullfile(ground_truth_images_folder));

smImage = imSmoother(img,'gauss',1);
imgFeat = canny(smImage, 2.25);
imgFeat = imgFeat./max(imgFeat(:));
[RES, imgBdry]=getBoundaries(imgFeat, inf);
imgBdry = logical(imgBdry./ 255);
imshow(imgBdry)

residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
residuals = sortrows(residuals, size(residuals, 2), 'descend');
residuals