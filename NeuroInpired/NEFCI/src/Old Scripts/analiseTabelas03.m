% Define o diretório que contém os arquivos .mat
diretorio = uigetdir('', 'Selecione o diretório que contém os arquivos .mat');

% Lista todos os arquivos .mat no diretório
arquivos = dir(fullfile(diretorio, '*.mat'));

% Loop por cada arquivo .mat
for i = 1:length(arquivos)
    % Carrega o arquivo .mat
    arquivo = load(fullfile(diretorio, arquivos(i).name));
    
    % Obtém o nome base do arquivo (sem extensão)
    [~, nomeBase, ~] = fileparts(arquivos(i).name);
    
    % Loop por cada variável no arquivo .mat
    nomesVariaveis = fieldnames(arquivo);
    for j = 1:length(nomesVariaveis)
        % Cria o nome do arquivo .csv
        nomeCSV = fullfile(diretorio, sprintf('%s_%s.csv', nomeBase, nomesVariaveis{j}));
        
        % Escreve a variável no arquivo .csv
        variavel = arquivo.(nomesVariaveis{j});
        
        % Verifica se é uma tabela antes de tentar escrever (para evitar erros)
        if istable(variavel)
            writetable(variavel, nomeCSV);
            
            % Leia o conteúdo do arquivo
            fid = fopen(nomeCSV, 'r');
            content = fread(fid, '*char')';
            fclose(fid);

            % Substitua pontos por vírgulas e vírgulas por ponto e vírgulas
            content_modified = strrep(content, '.', '#'); % uso temporário de #
            content_modified = strrep(content_modified, ',', ';');
            content_modified = strrep(content_modified, '#', ',');

            % Escreva o conteúdo modificado de volta no arquivo
            fid = fopen(nomeCSV, 'w');
            fwrite(fid, content_modified);
            fclose(fid);
        else
            warning('A variável %s no arquivo %s não é uma tabela e não foi salva como .csv.', ...
                nomesVariaveis{j}, arquivos(i).name);
        end
        
    end
end

disp('Conversão concluída!');

