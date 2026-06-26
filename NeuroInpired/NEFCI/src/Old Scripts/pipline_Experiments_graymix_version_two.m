% ENVIRONMENT SET UP
clc;
clear all;
close all;

KITT_COMP_MEASURES_PATH = '../../kitt/boundaryImageComparison';
path(path,KITT_COMP_MEASURES_PATH);
KITT_IMP_PATH = '../../kitt/generalImageProcessing';
path(path,KITT_IMP_PATH);

EXTERNAL_PATH = './external/';
path(path,EXTERNAL_PATH);

% Definição de pastas e parâmetros
test_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test';
ground_truth_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';
output_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG';
output_folder_mat = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG/Canny mat';

% Definir T-normas e outros parâmetros
T_norms = { 'GL' };
aggregationFunction = 'Fagg'; % Escolha a função aqui 
power = 0.1:0.1:1;
sigma = 2;
inc = 0.25;
f_value = 2.5;
init_value = 1.5;

% Obter lista de arquivos .jpg na pasta de imagens de teste
image_files = dir(fullfile(test_images_folder, '*.jpg'));
results_table = table();
canny_table = table();

% Inicialize a barra de carregamento
TnormBar = waitbar(0, 'Processando power...');

% Loop sobre as pastas
for p = 1:length(power)
    for t = 1:length(T_norms)
        Tn = T_norms{t};
        
        for i = 1:length(image_files)
            i_value = init_value;
            matrix_t = [];
            image_path = fullfile(test_images_folder, image_files(i).name);
            img_in = imread(image_path);
            img = double(rgb2gray(img_in));
            if max(img(:))>1.01
                img = img./255.0;
            end
            % Extrair nome dos arquivos Canny
            [~, name, ~] = fileparts(image_files(i).name);
            
            
            % Aplicar suavização em cada canal
            img = imSmoother(img, 'gauss', sigma);
                        
            % Caminho para a imagem de ground truth
            gt_image_file = fullfile(ground_truth_images_folder, [name '.mat']);
    
            % Verificar se a imagem de ground truth existe
            if exist(gt_image_file, 'file') ~= 2
                disp(['Imagem de ground truth não encontrada em: ' gt_image_file]);
                continue;
            end
    
            % Importar a imagem de ground truth
            gtImage = load(gt_image_file);
            
            while i_value < f_value
                [~, name, ~] = fileparts(image_files(i).name);
                matFileName = fullfile(output_folder_mat, sprintf('%f_%f_%s_%s.mat', i_value, p, Tn, name));
                
                if exist(matFileName, 'file')
                    load(matFileName, 'ft1');
                else
                    [ft1, ~, ~] = canny(img, i_value);
                    ft1 = ft1./max(ft1(:));
                    save(matFileName, 'ft1');
                end

                [~, canny1] = getBoundaries(ft1, inf);
                canny1 = logical(canny1./255);
                residuals1 = ComparisonResiduals('ejBCM-F', canny1, gtImage, 0.025);
                residuals1 = sortrows(residuals1, size(residuals1, 2), 'descend');
                result_canny1 = table({'GrayMix'},{i_value},{p},{Tn},{name}, residuals1(1,:), 'VariableNames', {'chanel','sigma','power','T-norm','Folder', 'Residuals'});
                canny_table = [canny_table; result_canny1];

                matrix_t = cat(3, matrix_t, ft1);
                i_value = i_value + inc;
            end

            % % Agregar as imagens usando a função escolhida e Fagg para cada grupo
            % imgPwinOrd_t = sort(matrix_t,3,'ascend');
            % 
            % N = size(matrix_t,3);
            % % params.tam: imagens; params.power.q: expoentes
            % measureWeights = powerMeasure(N, p);
            % 
            % measureWeights = permute(measureWeights, [1 3 2]);
            % 
            % % CT & CF integrals
            % %aggregatedImage_t = imgPwinOrd_t(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_t(:,:,2:N)-imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);
            % 
            % % CC integrals
            % aggregatedImage_t = min(1,imgPwinOrd_t(:,:,1) + sum(Fagg(imgPwinOrd_t(:,:,2:N),measureWeights(:,:,2:end),Tn)-Fagg(imgPwinOrd_t(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3));
            % 
            % % Clean lines
            % [Sal, imBdry] = getBoundaries((aggregatedImage_t), inf);
            % imgBdry = logical(imBdry ./ 255);
            % 
            % residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
            % residuals = sortrows(residuals, size(residuals, 2), 'descend');
            % 
            % % Adicionar os resultados à tabela
            % result_row = table({p},{Tn},{name}, residuals(1,:), 'VariableNames', {'power','T-norm','Folder', 'Residuals'});
            % results_table = [results_table; result_row];
        end
        waitbar(p / length(power), TnormBar, sprintf('Processando power... %d%%', round(p / length(power) * 100)));
    end
end

% Salvar as tabelas
% Formatar o nome do arquivo com os valores das variáveis
resultsFileName = sprintf('results_table_s%d__init_value_%g__f_value_%g_%s_%s.mat', ...
                          sigma, init_value, f_value, T_norms{1}, aggregationFunction);
cannyFileName = sprintf('canny_results_I_%g_F_%g_%s.mat', ...
                        init_value, f_value, T_norms{1});

% Salvar as tabelas com os nomes de arquivo formatados
save(fullfile(output_folder, resultsFileName), 'results_table');
save(fullfile(output_folder, cannyFileName), 'canny_table');
