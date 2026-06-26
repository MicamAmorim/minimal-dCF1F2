%'min', 'prod', 'lukasiewicz', 'hamacker', 'DP' LIDOS
T_norms = { 'OB', 'OmM', ...
    'ODiv', 'GM', 'HM', 'sine', ...
    'CF', 'CL', 'AVG', 'RS', 'GL', ...
    'FBPC', 'FNA', 'FNA2', 'FIM', 'FIP'};

% Pasta das imagens de ground truth
ground_truth_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/ground_truth/test/';

% Definir a função de agregação a ser usada
aggregationFunction = 'Fagg'; % Escolha a função aqui 
% Definir o parâmetro 'p' para a função de medida de poder
p = 2;
% T-norm
% Lista de sufixos de imagens suportados
supportedSuffixes = {'_ft', '_fx', '_fy'};

% Pasta raiz
root_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/Cannies/';
output_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/ENSEMBLE_AGG';
% Obter lista de pastas na pasta raiz
subfolders = dir(root_folder);
subfolders = subfolders([subfolders.isdir]);
subfolders = subfolders(~ismember({subfolders.name}, {'.', '..'}));

% Loop sobre as pastas
for t = 1:length(T_norms)

% Inicialize a barra de carregamento
h = waitbar(0, 'Processando empilhamento...');

% Inicializar tabela para armazenar os resultados
results_table = table();

% t-NORMA
Tn = T_norms{t};

for i = 1:length(subfolders)
    % Pasta atual
    folderPath = fullfile(root_folder, subfolders(i).name);
    % Inicializar matrizes para armazenar as imagens de cada grupo
    matrix_t = [];
    matrix_x = [];
    matrix_y = [];
    % Atualize a barra de carregamento
    waitbar(i / length(subfolders), h, sprintf('Processando empilhamento... %d%%', round(i / length(subfolders) * 100)));
    
    % Loop para carregar e converter imagens
    for j = 1:length(supportedSuffixes)
        suffix = supportedSuffixes{j};
        
        % Usando a função dir para listar todos os arquivos na pasta
        allImageFiles = dir(fullfile(folderPath, ['*' suffix '*.mat']));
        % params.tam: imagens; params.power.q: expoentes
        measureWeights = powerMeasure(length(allImageFiles),p);
        for k = 1:length(allImageFiles)
            imageFileName = allImageFiles(k).name;
            
            % Verifique se o nome do arquivo corresponde ao padrão numérico
            % após o sufixo usando expressões regulares
            pattern = [suffix '(\d+)'];
            match = regexp(imageFileName, pattern, 'tokens');
            
            if ~isempty(match)
                imageNumber = str2double(match{1});
                imagePath = fullfile(folderPath, imageFileName);

                data = load(imagePath);
                imagem = abs(data.data.image./max(data.data.image));
                imagem = 1 - imagem;
                [nx, ny] = size(imagem);
                
                %image=double(image./max(image(:,:)));
                switch suffix
                    case '_ft'
                        matrix_t = cat(3, matrix_t, imagem);
                    case '_fx'
                        matrix_x = cat(3, matrix_x, imagem);
                    case '_fy'
                        matrix_y = cat(3, matrix_y, imagem);
                end
            end
        end
    end
% Agregar as imagens usando a função escolhida e Fagg para cada grupo
imgPwinOrd_t = sort(matrix_t,3,'ascend');
imgPwinOrd_x = sort(matrix_x,3,'ascend');
imgPwinOrd_y = sort(matrix_y,3,'ascend');
N = size(matrix_t,3);

output_subfolder = [output_folder,'/', subfolders(i).name];

% Verificar se a pasta de destino existe, caso contrário, criar
if exist(output_subfolder, 'dir') ~= 7
    mkdir(output_subfolder);
end

measureWeights = permute(measureWeights, [1 3 2]);
aggregatedImage_t = imgPwinOrd_t(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_t(:,:,2:N)-imgPwinOrd_t(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);
aggregatedImage_x = imgPwinOrd_x(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_x(:,:,2:N)-imgPwinOrd_x(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);
aggregatedImage_y = imgPwinOrd_y(:,:,1).*measureWeights(1) + sum(Fagg(imgPwinOrd_y(:,:,2:N)-imgPwinOrd_y(:,:,1:N-1), measureWeights(:,:,2:end),Tn),3);

%% Color image visualization
%dtDiffColorMap=createColorMap([0.9, 0.9, 0.9],...
%                                         [0.14, 0.12, 0.1],...
%                                         [0.92, 0.37, 0],...
%                                         256);
%imgFeatColorMap = ind2rgb(round((1-aggregatedImage_t).*255),dtDiffColorMap);

% Salvar .mat
data.image = aggregatedImage_t;
output_filename01 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_t.mat']);
save(output_filename01, 'data');

% Salvar .mat
data.image = aggregatedImage_x;
output_filename02 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_x.mat']);
save(output_filename02, 'data');

% Salvar .mat
data.image = aggregatedImage_y;
output_filename03 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_y.mat']);
save(output_filename03, 'data');

% Salvar .png
output_filename11 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_t.png']);
% Salvar o resultado do Canny 2
imwrite(aggregatedImage_t, output_filename11);

% Salvar .png
output_filename12 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_x.png']);
% Salvar o resultado do Canny 2
imwrite(aggregatedImage_x, output_filename12);

% Salvar .png
output_filename13 = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_y.png']);
% Salvar o resultado do Canny 2
imwrite(aggregatedImage_y, output_filename13);


% Clean lines
[Sal, imBdry] = getBoundaries((1-aggregatedImage_t), inf);

% Save Clean lines
% Salvar .mat
data.image = imBdry;
output_filenameBdry = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_y.mat']);
save(output_filenameBdry, 'data');

% Salvar .png
output_filenameimBdry_png = fullfile(output_subfolder, [subfolders(i).name '_' Tn '_aggregatedImage_imBdry.png']);
% Salvar o resultado do imBdry
imwrite(imBdry, output_filenameimBdry_png);



% Caminho para a imagem de ground truth
gt_image_file = fullfile(ground_truth_images_folder, [subfolders(i).name '.mat']);

% Verificar se a imagem de ground truth existe
if exist(gt_image_file, 'file') ~= 2
    disp(['Imagem de ground truth não encontrada em: ' gt_image_file]);
    continue;
end

% Importar a imagem de ground truth
gtImage = load(gt_image_file);
imgBdry = logical(imBdry / 255);
residuals = ComparisonResiduals('ejBCM-F', imgBdry, gtImage, 0.025);
residuals
% Adicionar os resultados à tabela
result_row = table({subfolders(i).name}, residuals(1,:), 'VariableNames', {'Folder', 'Residuals'});
results_table = [results_table; result_row];

end

% Salvar a tabela na raiz
save(fullfile(root_folder, ['results_table_' Tn '.mat']), 'results_table');

% Feche a barra de carregamento quando o processo estiver concluído
close(h);
end



