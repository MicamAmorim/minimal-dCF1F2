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

    filtro = strcmp(tabelaAtual.('T-norm'), 'min');
    tabelaFiltrada1 = tabelaAtual(filtro, :);

    filtro = strcmp(tabelaAtual.('T-norm'), 'hamacker');
    tabelaFiltrada2 = tabelaAtual(filtro, :);

    filtro = strcmp(tabelaAtual.('T-norm'), 'FNA');
    tabelaFiltrada3 = tabelaAtual(filtro, :);
    
    % Calcula a média de cada coluna da tabela atual
    medias1 = mean(tabelaFiltrada1.Residuals);

    medias2 = mean(tabelaFiltrada2.Residuals);

    medias3 = mean(tabelaFiltrada3.Residuals);
    
    % Adiciona as médias à tabela de médias
    linhaAtual = table({'min'},{arquivos(idx).name}, medias1, 'VariableNames', [{'func'}, {'Experiment 2#'}, tabelaFiltrada1.Properties.VariableNames{2}]);
    tabelaMedias = [tabelaMedias; linhaAtual];

    linhaAtual = table({'hamacker'}, {arquivos(idx).name}, medias2, 'VariableNames', [{'func'}, {'Experiment 2#'}, tabelaFiltrada2.Properties.VariableNames{2}]);
    tabelaMedias = [tabelaMedias; linhaAtual];

    linhaAtual = table({'FNA'}, {arquivos(idx).name}, medias3, 'VariableNames', [{'func'}, {'Experiment 2#'}, tabelaFiltrada3.Properties.VariableNames{2}]);
    tabelaMedias = [tabelaMedias; linhaAtual];
end

% Mostra a tabela de médias
disp(tabelaMedias);

% Salva a tabela de médias em um arquivo CSV
nomeArquivoCSV = fullfile(pastaRaiz, 'MeanTableExperiment02.csv');
writetable(tabelaMedias, nomeArquivoCSV);
disp(['Tabela de médias salva em: ' nomeArquivoCSV]);

