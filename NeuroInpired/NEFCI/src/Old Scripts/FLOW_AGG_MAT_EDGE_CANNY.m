% Inicialize a barra de carregamento
h = waitbar(0, 'Processando Canny...');
% Pasta raiz das imagens de teste
test_images_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/dataset/images/test';

% Pasta de destino para salvar os resultados do Canny
canny_folder = 'D:/Desktop/EdgeDetection_Agg/Ensemble-Agg-ED/ResearchData/choquetEdges/BSDS5full/test/Cannies';

% Verificar se a pasta de destino existe, caso contrário, criar
if exist(canny_folder, 'dir') ~= 7
    mkdir(canny_folder);
end

% Obter lista de arquivos .jpg na pasta de imagens de teste
image_files = dir(fullfile(test_images_folder, '*.jpg'));

i_value = 0.4;
inc = 0;
while i_value < 2
    i_value = i_value + inc;
    % Loop sobre os arquivos .jpg
    for i = 1:length(image_files)
        
        % Caminho completo para a imagem
        image_path = fullfile(test_images_folder, image_files(i).name);
        
        % Importar a imagem
        img = imread(image_path);
    
        % Separar os canais RGB
        red_channel = img(:, :, 1);
        green_channel = img(:, :, 2);
        blue_channel = img(:, :, 3);
       
        % Criar a subpasta para salvar os resultados do Canny
        [~, name, ~] = fileparts(image_files(i).name);
        output_subfolder = fullfile(canny_folder, name);
        
        % Verificar se a subpasta existe, caso contrário, criar
        if exist(output_subfolder, 'dir') ~= 7
            mkdir(output_subfolder);
        end
        
        
        % Aplicar suavização em cada canal
        red_smImage = imSmoother(red_channel, 'gauss', 1);
        green_smImage = imSmoother(green_channel, 'gauss', 1);
        blue_smImage = imSmoother(blue_channel, 'gauss', 1);
        
        % Aplicar Canny em cada canal suavizado
        %red_imgFeat = canny(red_smImage, i_value);
        %green_imgFeat = canny(green_smImage, i_value);
        %blue_imgFeat = canny(blue_smImage, i_value);
        
        % Aplicar Canny na imagem suavizada RED
        [ft1,fx1,fy1] = canny(red_smImage, i_value);
    
        ft1 = ft1./max(ft1);
        fx1 = fx1./max(fx1);
        fy1 = fy1./max(fy1);
    
        % Aplicar Canny na imagem suavizada GREEN
        [ft2,fx2,fy2] = canny(green_smImage, i_value);
    
        ft2 = ft2./max(ft2);
        fx2 = fx2./max(fx2);
        fy2 = fy2./max(fy2);
    
        % Aplicar Canny na imagem suavizada BLUE
        [ft3,fx3,fy3] = canny(blue_smImage, i_value);
    
        ft3 = ft3./max(ft3);
        fx3 = fx3./max(fx3);
        fy3 = fy3./max(fy3);
        
        %% Salvando para red
        % Nome do arquivo de saída 1
        output_filename1 = fullfile(output_subfolder, [name '_canny_RED_ft' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 1
        imwrite(ft1, output_filename1);
    
        % Salvar .mat
        data.image = ft1;
        output_filename11 = fullfile(output_subfolder, [name '_canny_RED_ft' num2str(i_value) '.mat']);
        save(output_filename11, 'data');
    
        % Nome do arquivo de saída 2
        output_filename2 = fullfile(output_subfolder, [name '_canny_RED_fx' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 2
        imwrite(fx1, output_filename2);
    
        % Salvar .mat
        data.image = fx1;
        output_filename21 = fullfile(output_subfolder, [name '_canny_RED_fx' num2str(i_value) '.mat']);
        save(output_filename21, 'data');
    
        % Nome do arquivo de saída 3
        output_filename3 = fullfile(output_subfolder, [name '_canny_RED_fy' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 3 
        imwrite(fy1, output_filename3);
        
        % Salvar .mat
        data.image = fy1;
        output_filename31 = fullfile(output_subfolder, [name '_canny_RED_fy' num2str(i_value) '.mat']);
        save(output_filename31, 'data');
    
        %% Salvando para GREEN
        % Nome do arquivo de saída 1
        output_filename4 = fullfile(output_subfolder, [name '_canny_GREEN_ft' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 1
        imwrite(ft2, output_filename4);
    
        % Salvar .mat
        data.image = ft2;
        output_filename41 = fullfile(output_subfolder, [name '_canny_GREEN_ft' num2str(i_value) '.mat']);
        save(output_filename41, 'data');
    
        % Nome do arquivo de saída 2
        output_filename5 = fullfile(output_subfolder, [name '_canny_GREEN_fx' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 2
        imwrite(fx2, output_filename5);
    
        % Salvar .mat
        data.image = fx2;
        output_filename51 = fullfile(output_subfolder, [name '_canny_GREEN_fx' num2str(i_value) '.mat']);
        save(output_filename51, 'data');
    
        % Nome do arquivo de saída 3
        output_filename6 = fullfile(output_subfolder, [name '_canny_GREEN_fy' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 3 
        imwrite(fy2, output_filename6);
        
        % Salvar .mat
        data.image = fy2;
        output_filename61 = fullfile(output_subfolder, [name '_canny_GREEN_fy' num2str(i_value) '.mat']);
        save(output_filename61, 'data');
    
        %% Salvando para BLUE
        % Nome do arquivo de saída 1
        output_filename7 = fullfile(output_subfolder, [name '_canny_BLUE_ft' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 1
        imwrite(ft3, output_filename7);
        
        % Salvar .mat
        data.image = ft3;
        output_filename71 = fullfile(output_subfolder, [name '_canny_BLUE_ft' num2str(i_value) '.mat']);
        save(output_filename71, 'data');
    
        % Nome do arquivo de saída 2
        output_filename8 = fullfile(output_subfolder, [name '_canny_BLUE_fx' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 2
        imwrite(fx3, output_filename8);
        
        % Salvar .mat
        data.image = fx3;
        output_filename81 = fullfile(output_subfolder, [name '_canny_BLUE_fx' num2str(i_value) '.mat']);
        save(output_filename81, 'data');
    
        % Nome do arquivo de saída 3
        output_filename9 = fullfile(output_subfolder, [name '_canny_BLUE_fy' num2str(i_value) '.png']);
        % Salvar o resultado do Canny 3 
        imwrite(fy3, output_filename9);
        
        % Salvar .mat
        data.image = fy3;
        output_filename91 = fullfile(output_subfolder, [name '_canny_BLUE_fy' num2str(i_value) '.mat']);
        save(output_filename91, 'data');

        waitbar(i / length(subfolders), h, sprintf('Processando Canny... %d%%', round(i / length(subfolders) * 100)));
   
        
    end
    inc = inc + 0.2;
end

