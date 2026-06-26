clear all
close all
clc

binary_images_folder = 'C:/Users/Miqueias Amorim/OneDrive/Área de Trabalho/EdgeDetection_Agg/Ensemble-Agg-ED/Clean segments numeric/';
ground_truth_images_folder = 'C:/Users/Miqueias Amorim/OneDrive/Área de Trabalho/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';

binary_images = dir(fullfile(binary_images_folder, '*.png'));
ground_truth_images = dir(fullfile(ground_truth_images_folder, '*.mat'));
results = zeros(length(binary_images)+1, 3); % inicializa a matriz de resultados

for i = 1:length(binary_images)
    bnImage = imread(fullfile(binary_images_folder, binary_images(i).name));
    bnImage = im2gray(bnImage);
    threshold = graythresh(bnImage);
    bnImage = imbinarize(bnImage, threshold);

    gtImage = load(fullfile(ground_truth_images_folder, ground_truth_images(i).name));

    residuals = ComparisonResiduals('ejBCM-F', bnImage, gtImage, 0.025);
    results(i,:) = residuals(1,:); % guarda a primeira linha da matriz de resultados
    disp(results)
end
mean_results = mean(results, 1);
disp("___________________________")
disp(mean_results)

results(length(binary_images)+1,:) = mean(results, 1);
writematrix(results, 'C:/Users/Miqueias Amorim/OneDrive/Área de Trabalho/EdgeDetection_Agg/Ensemble-Agg-ED/output.txt');


%{
bnImage = imread('C:/Users/Miqueias Amorim/OneDrive/Área de Trabalho/EdgeDetection_Agg/Ensemble-Agg-ED/Ground Truth/2018.jpg');
gtImage = load('C:/Users/Miqueias Amorim/OneDrive/Área de Trabalho/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/2018.mat');
bnImage = im2gray(bnImage);

threshold = graythresh(bnImage);
bnImage = imbinarize(bnImage, threshold);

ComparisonResiduals('ejBCM-F', bnImage, gtImage, 0.025)
%}
