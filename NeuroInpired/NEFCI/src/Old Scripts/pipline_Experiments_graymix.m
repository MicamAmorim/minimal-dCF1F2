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


%% Canny : 2.25 | Smmoth : 

% Pasta raiz das imagens em RGB
test_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test';

% Pasta das imagens de ground truth
ground_truth_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';

output_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG';


% T-normas
%T_norms = { 'min', 'prod', 'lukasiewicz', 'hamacker', 'DP', ...
%             'OB', 'OmM', 'ODiv', 'GM', 'HM', 'sine', ...
%             'CF', 'CL', 'AVG', 'RS', 'GL', ...
%             'FBPC', 'FNA', 'FNA2', 'FIM', 'FIP'};

% Experimento 1
%T_norms = { 'min','hamacker', 'FNA'}; % min_hamacker_FNA

% Experimento 2
%T_norms = { 'prod','lukasiewicz', 'OB'}; % prod_lukasiewicz_OB

% Experimento 3
%T_norms = { 'OmM', 'ODiv', 'GM'}; % OmM_ODiv_GM

% Experimento 4
%T_norms = { 'HM', 'sine', 'CF'}; % HM_sine_CF

% Experimento 5
%T_norms = { 'CL', 'AVG', 'RS'}; % CL_AVG_RS

% Experimento 6
%T_norms = { 'GL', 'FBPC', 'FNA2'}; % GL_FBPC_FNA2

% Experimento 7
%T_norms = { 'FIM', 'FIP'}; % FIM_FIP

% Experimento bestResult
T_norms = { 'GL'};

% Definir a função de agregação a ser usada
aggregationFunction = 'Fagg'; % Escolha a função aqui 

% Definir o parâmetro 'p' para a função power mesure
power = 0.1:0.1:1;

% Definir o parâmetro sigma da filtragem gaussiana
sigma = 2; %3;

% Definindo valor inicial do loop
inc = 0.25;
f_value = 2.5;
init_value = 1.5;

% Obter lista de arquivos .jpg na pasta de imagens de teste
image_files = dir(fullfile(test_images_folder, '*.jpg'));

% Inicializar tabela para armazenar os resultados
results_table = table();
canny_table = table();

% Inicialize a barra de carregamento
TnormBar = waitbar(0, 'Processando power...');
% Loop sobre as pastas
for p = 1:length(power)
    for t = 1:length(T_norms)
        
        % t-NORMA
        Tn = T_norms{t};
        
        % Inicialize a barra de carregamento
        %h = waitbar(0, 'Processando Canny...');
        % Loop sobre os arquivos .jpg
        for i = 1:length(image_files)
            i_value = init_value;
            % Inicializar matrizes para armazenar as imagens de cada grupo
            matrix_t = [];
            
            % Caminho completo para a imagem
            image_path = fullfile(test_images_folder, image_files(i).name);
            
            % Importar a imagem
            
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
                
                % Aplicar Canny na imagem suavizada RED
                [ft1, ~, ~] = canny(img, i_value);
    
                ft1 = ft1./max(ft1(:));
    
                
                % Empilha os resultados dos canais
                               
                matrix_t = cat(3, matrix_t, ft1);
                
                % % Encontra borda para o canny diretamente

                [~, canny1] = getBoundaries(ft1, inf);
                % Calcula os residuos para cada canny 
                canny1 = logical(canny1./255);
                residuals1 = ComparisonResiduals('ejBCM-F', canny1, gtImage, 0.025);
                residuals1 = sortrows(residuals1, size(residuals1, 2), 'descend');

                result_canny1 = table({'GrayMix'},{i_value},{p},{Tn},{name}, residuals1(1,:), 'VariableNames', {'chanel','sigma','power','T-norm','Folder', 'Residuals'});
                canny_table = [canny_table; result_canny1];

                                
                i_value = i_value + inc;
            end
            % Agregar as imagens usando a função escolhida e Fagg para cada grupo
            imgPwinOrd_t = sort(matrix_t,3,'ascend');
    
            N = size(matrix_t,3);
            % params.tam: imagens; params.power.q: expoentes
            measureWeights = powerMeasure(N, p);
    
            measureWeights = permute(measureWeights, [1 3 2]);

            % CT & CF integrals
            %aggregatedImage_t = imgPwinOrd_t(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_t(:,:,2:N)-imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);
            
            % CC integrals
            aggregatedImage_t = min(1,imgPwinOrd_t(:,:,1) + sum(Fagg(imgPwinOrd_t(:,:,2:N),measureWeights(:,:,2:end),Tn)-Fagg(imgPwinOrd_t(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3));

            % Clean lines
            [Sal, imBdry] = getBoundaries((aggregatedImage_t), inf);
            imgBdry = logical(imBdry ./ 255);

            residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
            residuals = sortrows(residuals, size(residuals, 2), 'descend');
            %eval(name)
            %residuals
            % Adicionar os resultados à tabela
            result_row = table({p},{Tn},{name}, residuals(1,:), 'VariableNames', {'power','T-norm','Folder', 'Residuals'});
            results_table = [results_table; result_row];
    
            %waitbar(t / length(T_norms), TnormBar, sprintf('Processando T-norms... %d%%', round(t / length(T_norms) * 100)));
    
        end
    end
    waitbar(p / length(power), TnormBar, sprintf('Processando power... %d%%', round(p / length(power) * 100)));
end
%% Salvar a tabela FULL na raiz
save(fullfile(output_folder, 'results_table_s2__init_value_15__f_value_25_FIM_FIP_CC_integral_graymix.mat'), 'results_table');
save(fullfile(output_folder,'canny_results_I_15_F_25_graymix.mat'), 'canny_table')