% Define a pasta raiz
pastaRaiz = uigetdir; % Esta função abre uma janela para você selecionar o diretório
arquivos = dir(fullfile(pastaRaiz, '*.mat')); % Obtém uma lista de todos os arquivos .mat no diretório

% Inicializa a tabela de médias
tabelaMedias = table();

% Loop através de cada arquivo .mat
for idx = 1:length(arquivos)
    % Carrega o arquivo .mat atual
    arquivoAtual = fullfile(pastaRaiz, arquivos(idx).name);
    data = load(arquivoAtual);
    
    % Supomos que o arquivo .mat tem apenas uma variável que é uma tabela
    nomesVar = fieldnames(data);
    tabelaAtual = data.(nomesVar{1});
    
    % Calcula a média de cada coluna da tabela atual
    medias = mean(tabelaAtual.Residuals);
    
    % Adiciona as médias à tabela de médias
    linhaAtual = table({arquivos(idx).name}, medias, 'VariableNames', [{'Experiment 1#'}, tabelaAtual.Properties.VariableNames{2}]);
    tabelaMedias = [tabelaMedias; linhaAtual];
end

% Mostra a tabela de médias
disp(tabelaMedias);

% Salva a tabela de médias em um arquivo CSV
nomeArquivoCSV = fullfile(pastaRaiz, 'MeanTableExperiment01.csv');
writetable(tabelaMedias, nomeArquivoCSV);
disp(['Tabela de médias salva em: ' nomeArquivoCSV]);
