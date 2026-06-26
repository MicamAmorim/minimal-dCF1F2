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
% Pasta de saída dos resultados da agregação
output_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG';
% Pasta de saida dos resultados da detecção de bordas por canny
output_folder_mat = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG/Canny mat';


%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           T-normas
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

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

% Manual
T_norms = { 'GL'};

Tn1 = 'GL';
Tn2 = 'AVG';
%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           Dissimilaridade
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Função de dissimilaridade
d = 'abs_diff';
%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           Integração
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Definir a função de agregação a ser usada na pilha
aggregationFunction = 'D-XC'; % Escolha a função aqui {% 'CT-CF'; 'CC'; 'D-XC'; 'D-XCE'; 'D-F'; 'D-XCF1F2'; 'D-CF1F2'}

% Definir a função de agregação a ser usada nos canais
colorAgg = 'SqSum'; % Escolha a forma de agregar as cores% max; mean.
%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           Configurações
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
canny_table_out = 1;
canny_feat_out = 1;

% Definir o parâmetro 'p' para a função power mesure
power = 0.1:0.1:1;

% Definir o parâmetro sigma da filtragem gaussiana
sigma = 2; %3;

% Definindo valor inicial do loop
inc = 0.25;
f_value = 2.5;
init_value = 1.5;


%% 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%           Loop
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Obter lista de arquivos .jpg na pasta de imagens de teste
image_files = dir(fullfile(test_images_folder, '*.jpg'));

% Inicializar as tabelas para armazenar os resultados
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
            
            readed = 0;
          
            while i_value < f_value

                if canny_feat_out
                    % Obtém o nome do arquivo
                    matFileName = fullfile(output_folder_mat, sprintf('%f_%s.mat', i_value, name));
                    
                    % Se ele já existe, importa o seu .mat
                    if exist(matFileName, 'file')
                        load(matFileName, 'imgFeat');
                        matrix_t = cat(3, matrix_t, imgFeat);
                    % Caso contrário importa a imagem original, suaviza e aplica o canny aos canais suavizados
                    else
                        if readed == 0
                            
                            % Importar a imagem
                            
                            img = double(imread(image_path));
                            
                            if max(img(:))>1.01
                                img = img./255.0;
                            end
                            % Separar os canais RGB
                            red_channel = img(:, :, 1);
                            green_channel = img(:, :, 2);
                            blue_channel = img(:, :, 3);
                            
                            % Aplicar suavização em cada canal
                            red_smImage = imSmoother(red_channel, 'gauss', sigma);
                            green_smImage = imSmoother(green_channel, 'gauss', sigma);
                            blue_smImage = imSmoother(blue_channel, 'gauss', sigma);
                            
                            readed = 1;
                        end

                        % Aplicar Canny na imagem suavizada RED
                        [ft1, ~, ~] = canny(red_smImage, i_value);
               
                        % Aplicar Canny na imagem suavizada GREEN
                        [ft2, ~, ~] = canny(green_smImage, i_value);
                        
                        % Aplicar Canny na imagem suavizada BLUE
                        [ft3, ~, ~] = canny(blue_smImage, i_value);
                        
                        % Verifica o tipo de agregação RGB
                        if strcmp(colorAgg,'SqSum')
                            imgFeat = cat(3, ft1, ft2, ft3);
	                        imgFeat = sqrt(sum(imgFeat.^2,3));
        
                            imgFeat = imgFeat./max(imgFeat(:));
                            matrix_t = cat(3, matrix_t, imgFeat);
        
                        elseif strcmp(colorAgg,'max')
                            imgFeat = cat(3, ft1, ft2, ft3);
	                        imgFeat = max(imgFeat,[],3);
        
                            imgFeat = imgFeat./max(imgFeat(:));
                            matrix_t = cat(3, matrix_t, imgFeat);
                        elseif strcmp(colorAgg,'mean')
                            imgFeat = cat(3, ft1, ft2, ft3);
	                        imgFeat = mean(imgFeat,3);
        
                            imgFeat = imgFeat./max(imgFeat(:));
                            matrix_t = cat(3, matrix_t, imgFeat);
                        else
                            ft1 = ft1./max(ft1(:));
                            ft2 = ft2./max(ft2(:));
                            ft3 = ft3./max(ft3(:));
        
                            % Empilha os resultados dos canais
                            matrix_t = cat(3, matrix_t, ft1);
                            matrix_t = cat(3, matrix_t, ft2);
                            matrix_t = cat(3, matrix_t, ft3);

                            imgFeat = ft1;
                        end
                                save(matFileName, 'imgFeat');
                    end
                end 
                        

                if canny_table_out
                    [~, canny1] = getBoundaries(imgFeat, inf);
                    canny1 = logical(canny1./255);
                    residuals1 = ComparisonResiduals('ejBCM-F', canny1, gtImage, 0.025);
                    residuals1 = sortrows(residuals1, size(residuals1, 2), 'descend');
                    result_canny1 = table({'RGBMix'},{i_value},{p},{Tn},{name}, residuals1(1,:), 'VariableNames', {'chanel','sigma','power','T-norm','Folder', 'Residuals'});
                    canny_table = [canny_table; result_canny1];
                end
                
                i_value = i_value + inc;
            end
            % Agregar as imagens usando a função escolhida e Fagg para cada grupo
            imgPwinOrd_t = sort(matrix_t,3,'ascend');
    
            N = size(matrix_t,3);
            % params.tam: imagens; params.power.q: expoentes
            measureWeights = powerMeasure(N, p);
    
            measureWeights = permute(measureWeights, [1 3 2]);

            % CT & CF integrals
            if strcmp(aggregationFunction,'CT-CF')
                aggregatedImage_t = imgPwinOrd_t(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_t(:,:,2:N)-imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);
            
            % CC integrals
            elseif strcmp(aggregationFunction,'CC')
                aggregatedImage_t = min(1,imgPwinOrd_t(:,:,1) + sum(Fagg(imgPwinOrd_t(:,:,2:N),measureWeights(:,:,2:end),Tn)-Fagg(imgPwinOrd_t(:,:,1:N-1),measureWeights(:,:,2:end),Tn),3));
            
            % D-XC
            elseif strcmp(aggregationFunction,'D-XC')
                % Ajustado
                aggregatedImage_t = imgPwinOrd_t(:,:,1) + sum(Fagg(Diss(0, measureWeights(:,:,2:end), d), Diss(imgPwinOrd_t(:,:,2:N), imgPwinOrd_t(:,:,1:N-1),d),Tn), 3);
            
            % D-XCE
            elseif strcmp(aggregationFunction,'D-XCE')
                % If Fagg = product
                aggregatedImage_t = imgPwinOrd_t(:,:,1) +  sum(Diss(Fagg(imgPwinOrd_t(:,:,2:N), measureWeights(:,:,2:end),Tn), Fagg(imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn),d), 3);
            % D-F
            elseif strcmp(aggregationFunction,'D-F')
                % Ajustar integral para usar a Diss
                aggregatedImage_t = imgPwinOrd_t(:,:,1) + sum(Fagg(Diss(imgPwinOrd_t(:,:,2:N), imgPwinOrd_t(:,:,1:N-1),d),measureWeights(:,:,2:end), Tn), 3);
                        
            % D-XCF1F2
            elseif strcmp(aggregationFunction,'D-XCF1F2')
                % If Fagg = product
                aggregatedImage_t = imgPwinOrd_t(:,:,1) +  sum(Diss(Fagg(imgPwinOrd_t(:,:,2:N), measureWeights(:,:,2:end),Tn1), Fagg(imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn2),d), 3);
            
            % D-CF1F2
            elseif strcmp(aggregationFunction,'D-CF1F2')
                aggregatedImage_t = imgPwinOrd_t(:,:,1) + sum(Fagg(Diss(imgPwinOrd_t(:,:,2:N), imgPwinOrd_t(:,:,1:N-1),d),measureWeights(:,:,2:end), Tn), 3);
        

            end
            


            % Clean lines
            [Sal, imBdry] = getBoundaries((aggregatedImage_t), inf);
            imgBdry = logical(imBdry ./ 255);

            residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
            residuals = sortrows(residuals, size(residuals, 2), 'descend');

            % Adicionar os resultados à tabela
            result_row = table({p},{Tn},{name}, residuals(1,:), 'VariableNames', {'power','T-norm','Folder', 'Residuals'});
            results_table = [results_table; result_row];
    
    
        end
    end
    waitbar(p / length(power), TnormBar, sprintf('Processando power... %d%%', round(p / length(power) * 100)));
end
%% Salvar a tabela FULL na raiz
% Salvar as tabelas
% Formatar o nome do arquivo com os valores das variáveis
resultsFileName = sprintf('results_table_RGBMix_s%d__init_value_%g__f_value_%g_%s_%s.mat', ...
                          sigma, init_value, f_value, T_norms{1}, aggregationFunction);
cannyFileName = sprintf('canny_results_RGBMix_I_%g_F_%g_%s.mat', ...
                        init_value, f_value, T_norms{1});

% Salvar as tabelas com os nomes de arquivo formatados
save(fullfile(output_folder, resultsFileName), 'results_table');
save(fullfile(output_folder, cannyFileName), 'canny_table');