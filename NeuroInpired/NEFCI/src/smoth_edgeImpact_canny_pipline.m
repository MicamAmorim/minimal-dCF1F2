%%% Full experiment

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% ENVIRONMENT SET UP
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clc;
clear all;
close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
path(path,KITT_COMP_MEASURES_PATH);
KITT_IMP_PATH = '../../kitt/generalImageProcessing';
path(path,KITT_IMP_PATH);

EXTERNAL_PATH = './external/';
path(path,EXTERNAL_PATH);

Experiment.mshift.spatialSupport=5;
Experiment.mshift.tonalSupport=25;
Experiment.mshift.stopCondition=0.05;


Experiment.grav.iterations = 50;%30, 50
Experiment.grav.minDistInfFactor = 0.02;%0.05, 0.02
Experiment.grav.gConst = 0.05;%0.05
Experiment.grav.colorFactor = 70;%20, 70
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

Experiment.mshift.spatialSupport=1;
Experiment.mshift.tonalSupport=25;
Experiment.mshift.stopCondition=0.05; %0.05
%%
% Pasta raiz das imagens em RGB
test_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test';

% Pasta das imagens de ground truth
ground_truth_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';
% Pasta de saída dos resultados da agregação
output_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG';
% Pasta de saida dos resultados da detecção de bordas por canny
output_folder_mat = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG/Canny mat smooth';
%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           Loop
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Obter lista de arquivos .jpg na pasta de imagens de teste
image_files = dir(fullfile(test_images_folder, '*.jpg'));
sigma_start = 0.1;
sigma_end = 5;
sigma_step = 0.2;

i_value = 1.25:1:5.25; %2.25;
colorAgg = 'SqSum';
smooth_metod = 'gauss';
%smooth_metod = 'grav';
%smooth_metod = 'mshift';

canny_feat_out = 1;
% Inicialização da tabela de resultados
results = [];

% Inicialize a barra de carregamento
TnormBar = waitbar(0, 'Processando...');
% Processamento para cada valor de sigma2
for j = 1:length(i_value)
    for i = 1:length(image_files)
            
            % Caminho completo para a imagem
            image_path = fullfile(test_images_folder, image_files(i).name);
            % Extrair nome dos arquivos Canny
            [~, name, ~] = fileparts(image_files(i).name);
            
            % Caminho para a imagem de ground truth
            gt_image_file = fullfile(ground_truth_images_folder, [name '.mat']);
    
            % Verificar se a imagem de ground truth existe
            if exist(gt_image_file, 'file') ~= 2
                disp(['Imagem de ground truth não encontrada em: ' gt_image_file]);
                continue;
            end
    
            % Importar a imagem de ground truth
            gtImage = load(gt_image_file);
            
            %readed = 0;
            
            for sigma = sigma_start:sigma_step:sigma_end
    
                if canny_feat_out
                    % Obtém o nome do arquivo
                    matFileName = fullfile(output_folder_mat, sprintf('%f_%f_%s_%s.mat', sigma, i_value(j), name, smooth_metod));
                    
                    % Se ele já existe, importa o seu .mat
                    if exist(matFileName, 'file')
                        load(matFileName, 'imgFeat');
                        
                    % Caso contrário importa a imagem original, suaviza e aplica o canny aos canais suavizados
                    else
                        %if readed == 0
                            
                        % Importar a imagem
                        
                        img = imread(image_path);
    
                        if ~(strcmp(smooth_metod,'mshift'))
                            if max(img(:))>1.01
                                img = double(img)./255.0;
                            end
                        end
                        
                        
                        % Aplicar suavização em cada canal
                        if strcmp(smooth_metod,'grav')
                           Experiment.grav.iterations = int8(sigma*10);%30, 50
                           [rgb_smImage, ~] = gravitationalSmoothing(img, Experiment.grav.iterations, Experiment.grav);
    
                           red_smImage = rgb_smImage(:, :, 1);
                           green_smImage = rgb_smImage(:, :, 2);
                           blue_smImage = rgb_smImage(:, :, 3);
                        
                        elseif strcmp(smooth_metod,'mshift')
                            Experiment.mshift.spatialSupport = sigma*10;
                            rgb_msImage = imSmoother(img,'mshift',Experiment.mshift.spatialSupport, Experiment.mshift.tonalSupport, Experiment.mshift.stopCondition);
                            
                            red_smImage = rgb_msImage(:, :, 1);
                            green_smImage = rgb_msImage(:, :, 2);
                            blue_smImage = rgb_msImage(:, :, 3);
                        else
                            % Separar os canais RGB
                            red_channel = img(:, :, 1);
                            green_channel = img(:, :, 2);
                            blue_channel = img(:, :, 3);
                            red_smImage = imSmoother(red_channel, smooth_metod, sigma);
                            green_smImage = imSmoother(green_channel, smooth_metod, sigma);
                            blue_smImage = imSmoother(blue_channel, smooth_metod, sigma);
                        end
                            
                            %readed = 1;
                        %end
    
                        % Aplicar Canny na imagem suavizada RED
                        [ft1, ~, ~] = canny(red_smImage, i_value(j));
               
                        % Aplicar Canny na imagem suavizada GREEN
                        [ft2, ~, ~] = canny(green_smImage, i_value(j));
                        
                        % Aplicar Canny na imagem suavizada BLUE
                        [ft3, ~, ~] = canny(blue_smImage, i_value(j));
                        
                        % Verifica o tipo de agregação RGB
                        if strcmp(colorAgg,'SqSum')
                            imgFeat = cat(3, ft1, ft2, ft3);
                            imgFeat = sqrt(sum(imgFeat.^2,3));
        
                            imgFeat = imgFeat./max(imgFeat(:));
        
                        elseif strcmp(colorAgg,'max')
                            imgFeat = cat(3, ft1, ft2, ft3);
                            imgFeat = max(imgFeat,[],3);
        
                            imgFeat = imgFeat./max(imgFeat(:));
                        elseif strcmp(colorAgg,'mean')
                            imgFeat = cat(3, ft1, ft2, ft3);
                            imgFeat = mean(imgFeat,3);
        
                            imgFeat = imgFeat./max(imgFeat(:));
                        end
                        save(matFileName, 'imgFeat');
                    end
                end
                [~, canny1] = getBoundaries(imgFeat, inf);
                canny1 = logical(canny1./255);
                residuals1 = ComparisonResiduals('ejBCM-F', canny1, gtImage, 0.025);
                residuals1 = sortrows(residuals1, size(residuals1, 2), 'descend');
    
                % Armazenamento dos resultados
                results = [results; {name, sigma, i_value(j), residuals1(1,1), residuals1(1,2), residuals1(1,3)}];
            end
    waitbar(i / length(image_files), TnormBar, sprintf('Processando... %d%%', round(i / length(image_files) * 100)));
    end
end
% Criação da tabela
results_table = cell2table(results, 'VariableNames', {'Image', 'SigmaBlur', 'sigmaCanny', 'Prec', 'Rec', 'F'});
cannyFileName = sprintf('canny_Edge_Impact_results_1to5_01to5_mshift');
save(fullfile(output_folder, cannyFileName), 'results_table');
% Exibição da tabela
disp(results_table);
    