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

T_norms = {'GL'};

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
%canny_table = table();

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
            
            img = double(imread(image_path));
            
            if max(img(:))>1.01
                img = img./255.0;
            end
            % Separar os canais RGB
            red_channel = img(:, :, 1);
            green_channel = img(:, :, 2);
            blue_channel = img(:, :, 3);
            
            % Extrair nome dos arquivos Canny
            [~, name, ~] = fileparts(image_files(i).name);
            
            
            % Aplicar suavização em cada canal
            red_smImage = imSmoother(red_channel, 'gauss', sigma);
            green_smImage = imSmoother(green_channel, 'gauss', sigma);
            blue_smImage = imSmoother(blue_channel, 'gauss', sigma);
            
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
                [ft1, ~, ~] = canny(red_smImage, i_value);
    
                ft1 = ft1./max(ft1(:));
    
                % Aplicar Canny na imagem suavizada GREEN
                [ft2, ~, ~] = canny(green_smImage, i_value);
    
                ft2 = ft2./max(ft2(:));
    
                % Aplicar Canny na imagem suavizada BLUE
                [ft3, ~, ~] = canny(blue_smImage, i_value);
    
                ft3 = ft3./max(ft3(:));
    
                % Empilha os resultados dos canais
                
                matrix_t = cat(3, matrix_t, ft1);
                matrix_t = cat(3, matrix_t, ft2);
                matrix_t = cat(3, matrix_t, ft3);
                
                i_value = i_value + inc;
            end
            % Agregar as imagens usando a função escolhida e Fagg para cada grupo
            imgPwinOrd_t = sort(matrix_t,3,'ascend');
    
            N = size(matrix_t,3);

            % params.tam: imagens; params.power.q: expoentes
            measureWeights = powerMeasure(N, p);
    
            measureWeights = permute(measureWeights, [1 3 2]);

            tamW = [17, 17];
            params.aggregationType = "CC";
            params.tam = N;
            
            aggregatedImage_t = aggregateImages(imgPwinOrd_t, p, Tn, tamW, params);
            imshow(aggregatedImage_t)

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

        end
    end
    waitbar(p / length(power), TnormBar, sprintf('Processando power... %d%%', round(p / length(power) * 100)));
end

save(fullfile(output_folder, ['results_table_s2__init_value_15__f_value_25_GL_CC_integral_window33.mat']), 'results_table');

function imgFeat = aggregateImages(matrix_t, p, Tn, tamW, params)
    % Ordena as imagens na terceira dimensão
    imgPwinOrd_t = sort(matrix_t, 3, 'ascend');
    N = size(matrix_t, 3);
    
    % Calcula os pesos de medida
    measureWeights = powerMeasure(N, p);
    measureWeights = permute(measureWeights, [1 3 2]);

    
    % Escolhe entre os métodos de agregação CT & CF ou CC
    if params.aggregationType == "CTCF"
        aggregatedImage_t = imgPwinOrd_t(:, :, 1).*measureWeights(1) + ...
            sum(Fagg(imgPwinOrd_t(:, :, 2:N) - imgPwinOrd_t(:, :, 1:N-1), measureWeights(:, :, 2:end), Tn), 3);
    elseif params.aggregationType == "CC"
        aggregatedImage_t = min(1, imgPwinOrd_t(:, :, 1) + ...
            sum(Fagg(imgPwinOrd_t(:, :, 2:N), measureWeights(:, :, 2:end), Tn) - ...
            Fagg(imgPwinOrd_t(:, :, 1:N-1), measureWeights(:, :, 2:end), Tn), 3));
    else
        error('Unknown aggregation type.');
    end
    

    
    imgP = padarray(aggregatedImage_t, [floor(tamW(1)/2) floor(tamW(2)/2)], 'symmetric');
    [~, imgPwin] = im2col_3D_sliding_v1(imgP, [tamW(1) tamW(2)], [1 1]);

    % Remove a linha central dos patches
    imgPwin(round(size(imgPwin, 1) / 2), :, :, :) = [];
    imgDiff = abs(bsxfun(@minus, imgPwin, permute(aggregatedImage_t, [3 1 2])));

    % Ordena as diferenças
    imgPwinOrd = sort(imgDiff, 1, 'ascend');
    N = size(imgPwin, 1);
    
    p = tamW(1)*tamW(2);
    m = powerMeasure(N, p);
    m = permute(m, [2 1 3]);
    % Agrega usando a função Fagg


    res = min(1, imgPwinOrd(1, :, :) + sum(Fagg(imgPwinOrd(2:N, :, :), m(2:end, :, : ), Tn) - Fagg(imgPwinOrd(1:N-1, :, :), m(2:end, :, : ), Tn), 1));
    
    
    % Ajusta a imagem resultante
    imgFeat = permute(res, [2 3 1]);

    %imgFeat = imgFeat ./ max(imgFeat(:));


    
    return;
end

