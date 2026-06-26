% Pasta raiz

root_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG/';

% Pasta das imagens de ground truth
ground_truth_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';

% Obter lista de pastas na pasta raiz
subfolders = dir(root_folder);
subfolders = subfolders([subfolders.isdir]);
subfolders = subfolders(~ismember({subfolders.name}, {'.', '..'}));

% Inicializar tabela para armazenar os resultados
results_table = table();

% Loop sobre as pastas
for i = 1:length(subfolders)
    % Pasta atual
    current_folder = fullfile(root_folder, subfolders(i).name);
    
    %nomes = ["Min", "product", "lukasiewicz", "drastic", "nilpotent", "hamatcher"]
    % Verificar se contém o arquivo _agregation_canny__Min.mat
    mat_file = fullfile(current_folder, '_agregation_canny__Min_p_0.5.mat');
    if exist(mat_file, 'file') ~= 2
        disp(['Arquivo não encontrado em: ' current_folder]);
        continue;
    end
    
    % Importar o arquivo _agregation_canny__Min.mat
    data = load(mat_file);
    img = data.image./max(data.image);

    % Normalizar os valores entre 0 e 255
    img = (img - min(img(:))) / (max(img(:)) - min(img(:))) * 255;
    
    % Obter o nome da pasta atual
    [~, folder_name, ~] = fileparts(current_folder);
    
    % Caminho para a imagem de ground truth
    gt_image_file = fullfile(ground_truth_images_folder, [folder_name '.mat']);
    
    % Verificar se a imagem de ground truth existe
    if exist(gt_image_file, 'file') ~= 2
        disp(['Imagem de ground truth não encontrada em: ' gt_image_file]);
        continue;
    end
    
    % Importar a imagem de ground truth
    gtImage = load(gt_image_file);
    
    % Aplicar os passos para processamento de imagem
    smImage = imSmoother(img, 'gauss', 1);
    imgFeat = canny(smImage, 2.25);

    [RES, imgBdry] = getBoundaries(img, inf);

    % Pasta de saída
    output_folder = fullfile(root_folder, 'OUT');
    
    % Verificar se a pasta de saída existe, caso contrário, criar
    if exist(output_folder, 'dir') ~= 7
        mkdir(output_folder);
    end
    
    % Nome do arquivo de saída
    output_filename = fullfile(output_folder, [subfolders(i).name '.png']);
    
    % Salvar imgBdry como imagem PNG
    imwrite(imgBdry, output_filename);

    %Normaliza imgBdry para a análise
    imgBdry = logical(imgBdry / 255);
    residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
    
    % Adicionar os resultados à tabela
    result_row = table({subfolders(i).name}, residuals(1,:), 'VariableNames', {'Folder', 'Residuals'});
    results_table = [results_table; result_row];
end

% Salvar a tabela na raiz
save(fullfile(root_folder, 'results_table.mat'), 'results_table');
