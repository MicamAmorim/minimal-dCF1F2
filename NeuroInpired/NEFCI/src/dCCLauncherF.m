%% runExperiment.m
% Launcher to execute the experiment with the 'dCC' function using t-norms 'prod', 'min', 'lukasiewicz', etc.
% Now passing through multiple dissimilarityFunctions.

%%% RODAR O EXPERIMENTO COMPLETO
% Clear the environment
clear all; close all; clc;

% Define the OS_MODE (adjust according to your operating system)
OS_MODE = 'windows'; % Options: 'linux', 'mac', 'windows'

% Define the ROOT_FOLDER based on OS_MODE
if strcmp(OS_MODE, 'linux')
    ROOT_FOLDER = '/home/lab/';
elseif strcmp(OS_MODE, 'mac')
    ROOT_FOLDER = '/Users/lab/Research/';
elseif strcmp(OS_MODE, 'windows')
    ROOT_FOLDER = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/';
else
    error('Unknown OS_MODE [%s]', OS_MODE);
end



% Define experiment parameters
Experiment.set = 'test';
Experiment.experimentName = 'dCCExperiment';
Experiment.databaseName = 'BSDS5full';

% Define diretórios (folders)
Experiment.orgDir = [ROOT_FOLDER 'dataset/images/' Experiment.set '/'];      % Original images
Experiment.gtBnDir = [ROOT_FOLDER 'dataset/ground_truth/' Experiment.set '/']; 
Experiment.researchDataDir = [ROOT_FOLDER 'ResearchData/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];
Experiment.publishDataDir = [ROOT_FOLDER 'Publishing/' Experiment.experimentName '/' Experiment.databaseName '/' Experiment.set '/'];

Experiment.smDir = [Experiment.researchDataDir 'sm/'];
Experiment.featImDir = [Experiment.researchDataDir 'featIm/'];
Experiment.featImDirColor = [Experiment.researchDataDir 'featImColor/'];
Experiment.bdryDir = [Experiment.researchDataDir 'bn/'];
Experiment.bdryPublishDir = [Experiment.publishDataDir 'bn/'];
Experiment.cpDir = [Experiment.researchDataDir 'cp/'];
Experiment.plotsDir = [Experiment.researchDataDir 'plots/'];
Experiment.tablesDir = [Experiment.researchDataDir 'tables/']; % Novo diretório para tabelas

% Define image ranges (adjust as needed)
Experiment.imagesRange = [1 200]; % Ajuste conforme necessário

% Cria os diretórios necessários
dirsToCreate = {Experiment.researchDataDir, Experiment.publishDataDir, Experiment.smDir, ...
                Experiment.featImDir, Experiment.featImDirColor, Experiment.bdryDir, ...
                Experiment.bdryPublishDir, Experiment.cpDir, Experiment.plotsDir, Experiment.tablesDir};
for i = 1:length(dirsToCreate)
    if ~exist(dirsToCreate{i}, 'dir')
        mkdir(dirsToCreate{i});
    end
end

% Prefixos e extensões
Experiment.smPrefix = 'sm-';
Experiment.ftPrefix = 'ft-';
Experiment.bdryPrefix = 'bdry-';
Experiment.cpPrefix = 'cp-';
Experiment.imageExt = 'png';
Experiment.orgImagesExt = 'jpg';
Experiment.dataExt = 'mat';

% Flags de gravação de imagens
Experiment.SmWriter = 1;
Experiment.FtWriter = 1;
Experiment.BdryWriter = 1;
Experiment.CpWriter = 1;
Experiment.doCpMaker = 1;

% Force reprocessing
Experiment.forceSmMaker = 0;
Experiment.forceFtMaker = 0; % Modificado para não forçar reprocessamento
Experiment.forceBdryMaker = 0; % Modificado para não forçar reprocessamento
Experiment.forceCpMaker = 0; % Modificado para não forçar reprocessamento

Experiment.verbose = 1;

% Threshold para salvar imagens
Experiment.thres_plot = 0.75; % Limiar para salvar imagens

% Parâmetros para smoothing
Experiment.grav.iterations = 50;      % ex.: 30, 50
Experiment.grav.minDistInfFactor = 0.02; % ex.: 0.05, 0.02
Experiment.grav.gConst = 0.05;       
Experiment.grav.colorFactor = 70;     % ex.: 20, 70
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

% Define measures e t-norms
Experiment.config.measure = {'power'};
Experiment.params.measure.power.q = [0.1]; % Usando q = 0.1, 0.2, 1
Experiment.params.Sigma = 2; % Define sigma for smoothing

Experiment.config.F = {'dCC', {'prod','min','lukasiewicz','AVG', 'hamacher', 'DP', ...
                                'OB', 'OmM', 'ODiv', 'GM', 'HM', 'sine', 'CF', 'CL',...
                                'RS', 'GL', 'FBPC', 'FNA', 'FNA2', 'FIM','FIP'}, {}}; 
% e.g.: "dCC" com t-norms {'prod','min','lukasiewicz','AVG'} 'prod','min','lukasiewicz','AVG', 'hamacher', 'DP', ...
                                %'OB', 'OmM', 'ODiv', 'GM', 'HM', 'sine', 'CF', 'CL',...
                                %'RS', 'GL', 'FBPC', 'FNA', 'FNA2', 'FIM','FIP'

% Lista de dissimilaridades que desejamos testar
Experiment.config.dissimList = {'abs_diff', 'sqrt_abs_diff', 'diff_square', ... 
    'sqrt_abs_abs_diff', 'abs_diff_squares','diff_sqrt_square'}; %'abs_diff', 'sqrt_abs_diff', 'diff_square', ... ,'sqrt_abs_abs_diff', 'abs_diff_squares', 

% Parâmetros adicionais
Experiment.tamW = [3 3];
Experiment.smoothingMethod = {'grav'}; % Opções: 'gauss', 'grav', 'mshift', ...
Experiment.gauss.sigma = 2;            % Sigma para Gaussian smoothing
Experiment.p = 0.35;
Experiment.map = gray(256);
Experiment.matching = 'ejBCM-F';
Experiment.matchingTolerance = 0.025;

% Parâmetros da measure
Experiment.params.measure.tam = prod(Experiment.tamW) - 1;

% Prepara o nome completo das measures de power
if ismember('power', Experiment.config.measure)
    mName = cell(1, length(Experiment.params.measure.power.q));
    for idxQ = 1:length(Experiment.params.measure.power.q)
        mName{1, idxQ} = ['power-' num2str(Experiment.params.measure.power.q(idxQ))];
    end
    idxPower = find(not(cellfun('isempty', strfind(Experiment.config.measure, 'power'))));
    Experiment.config.measure = [Experiment.config.measure(idxPower) Experiment.config.measure(1:end ~= idxPower)];
    Experiment.config.measureComplete = [mName Experiment.config.measure(1:end ~= idxPower)];
else
    Experiment.config.measureComplete = Experiment.config.measure;
end

% Prepara a lista de funções (Choquet / T-norms) em funcList
Experiment.funcList = {};
for idxChoquetType = 1:size(Experiment.config.F, 1)
    choquetType = Experiment.config.F{idxChoquetType, 1};
    % Convert choquetType to cell if necessary
    if ismember(choquetType, {'CTM', 'CC', 'dCC'})
        numTNorms = size(Experiment.config.F{idxChoquetType, 2}, 2);
        choquetTypeCell = repmat({choquetType}, [numTNorms, 1]);
        tNorms = Experiment.config.F{idxChoquetType, 2}';
        dashCells = repmat({'-'}, [numTNorms, 1]);
        Experiment.funcList = [Experiment.funcList; choquetTypeCell, tNorms, dashCells];
    else
        % Se tiver outros tipos, acrescentar aqui
    end
end

% Número de resultados esperados por imagem/dissimilarity
Experiment.numRes = size(Experiment.config.F{1, 2}, 2) * length(Experiment.params.measure.power.q);

% Carrega lista de imagens
imagesList = dir(fullfile(Experiment.orgDir, ['*.' Experiment.orgImagesExt]));

fprintf('\n------\n All In One Maker (aioMaker)\n------\n');

% Índices de imagens para processar
imagesFrom = Experiment.imagesRange(1);
imagesTo = min(Experiment.imagesRange(2), length(imagesList));

% -------------------------------------------------------------------------
% Dados da barra de progresso
% -------------------------------------------------------------------------
% Número total de dissimilaridades e imagens para processar
% Cálculo do número total de passos
numDissimilarities = length(Experiment.config.dissimList);       % Número de dissimilaridades
numTNorms = size(Experiment.config.F{1, 2}, 2);                  % Número de t-norms
numMeasures = length(Experiment.params.measure.power.q);         % Número de medidas (e.g., power-qValue)
numImages = imagesTo - imagesFrom + 1;                           % Número de imagens no intervalo
totalSteps = numDissimilarities * numTNorms * numMeasures * numImages;

currentStep = 0; % Inicializa contador de passos

% Inicializa a barra de progresso
hWaitBar = waitbar(0, 'Iniciando processamento...', 'Name', 'Progresso Geral');

% -------------------------------------------------------------------------
% Estrutura para armazenar resultados quantitativos de TODAS as dissimilaridades
% -------------------------------------------------------------------------
quantitativeResults = struct('images', []);
totalTall = 0;
imgDone = 0;

% -------------------------------------------------------------------------
% Loop sobre cada função de dissimilaridade
% -------------------------------------------------------------------------
for idxD = 1:length(Experiment.config.dissimList)
    
    % Ajusta a dissimilaridade atual
    currentDissim = Experiment.config.dissimList{idxD};
    Experiment.params.dissimilarityFunction = currentDissim; 

    % Para cada imagem do conjunto
    for imgIdx = imagesFrom:imagesTo
        
        % Lê imagem
        fullImageName = imagesList(imgIdx).name;
        rawImageName = regexprep(fullImageName, strcat('.', Experiment.orgImagesExt), '');
        imagePath = strcat(Experiment.orgDir, fullImageName);

        fprintf('\nStarting image %d (%s) with dissimilarity=%s...\n', ...
            imgIdx, rawImageName, currentDissim);

        totalT = 0; 
        img = imread(imagePath);
        if size(img, 3) == 3
            img = rgb2gray(img);
        end
        img = double(img) ./ 255;

        % -----------------------------
        % Smoothing
        % -----------------------------
        smoothingMethod = Experiment.smoothingMethod{1};
        config = num2str(Experiment.gauss.sigma);

        % Cria subpastas para os resultados desta imagem
        imgSmDir = fullfile(Experiment.smDir, rawImageName);
        imgFeatImDir = fullfile(Experiment.featImDir, rawImageName);
        imgFeatImDirColor = fullfile(Experiment.featImDirColor, rawImageName);
        imgBdryDir = fullfile(Experiment.bdryDir, rawImageName);
        imgBdryPublishDir = fullfile(Experiment.bdryPublishDir, rawImageName);
        imgCpDir = fullfile(Experiment.cpDir, rawImageName);
        imgTablesDir = fullfile(Experiment.tablesDir, rawImageName);

        dirsToCreateImg = {imgSmDir, imgFeatImDir, imgFeatImDirColor, ...
                           imgBdryDir, imgBdryPublishDir, imgCpDir, imgTablesDir};
        for i = 1:length(dirsToCreateImg)
            if ~exist(dirsToCreateImg{i}, 'dir')
                mkdir(dirsToCreateImg{i});
            end
        end

        smFileName = sprintf('%s%s-%s-[%s].%s', Experiment.smPrefix, rawImageName, ...
            smoothingMethod, config, Experiment.imageExt);
        smFilePath = fullfile(imgSmDir, smFileName);

        % Gera/Carrega imagem suavizada
        tic;
        if ~exist(smFilePath, 'file') || Experiment.forceSmMaker == 1
            if strcmp(smoothingMethod, 'gauss')
                smImage = imgaussfilt(img, Experiment.gauss.sigma);
            elseif strcmp(smoothingMethod, 'mshift')
                smImage = imSmoother(img, 'mshift');
            elseif strcmp(smoothingMethod,'grav')
                [smImage, ~] = gravitationalSmoothing(img, ...
                    Experiment.grav.iterations, Experiment.grav);
            else
                error('Wrong smoothing method %s at smMaker.', smoothingMethod);
            end

            if Experiment.SmWriter
                imwrite(smImage, smFilePath);
            end
        else
            smImage = double(imread(smFilePath));
            if max(smImage(:)) > 1.001
                smImage = smImage ./ 255;
            end
        end
        tSmoo = toc;

        % Carrega ground truth, se existir
        gtPath = fullfile(Experiment.gtBnDir, [rawImageName '.' Experiment.dataExt]);
        if exist(gtPath, 'file')
            gtData = load(gtPath);
            gtImages = gtData.groundTruth;
        else
            warning('Ground truth not found for %s.', rawImageName);
            gtImages = [];
        end

        idxRes = 1;
        % Inicializa resultados desta imagem
        imgResults = struct();
        imgResults.name = rawImageName;
        imgResults.results = [];

        % -----------------------------------------------------------------
        % Loop sobre as combinações (Choquet type e t-norms)
        % -----------------------------------------------------------------
        for idxFunc = 1:size(Experiment.funcList, 1)
            choquetType = Experiment.funcList{idxFunc, 1};
            F = Experiment.funcList{idxFunc, 2}; % t-norm ('prod', 'min', 'lukasiewicz', etc.)

            % -----------------------------------------------------------------
            % Loop sobre as medidas (no caso, "power-qValue")
            % -----------------------------------------------------------------
            for idxMeasure = 1:length(Experiment.config.measureComplete)
                measureType = Experiment.config.measureComplete{idxMeasure};
                qValue = Experiment.params.measure.power.q(idxMeasure);

                % Calcula pesos
                mW = powerMeasure(Experiment.params.measure.tam + 1, qValue)';

                % Nome do arquivo de resultados parciais
                % form:  measureType - choquetType - F - qValue - smoothingMethod - dissimFunc - NoInv
                combinationName = sprintf('%s-%s-%s-%s-%s-%s-%s', ...
                    measureType, choquetType, F, num2str(qValue), ...
                    smoothingMethod, currentDissim, 'NoInv');

                ftFileName   = sprintf('%s%s.%s',  Experiment.ftPrefix,   combinationName, Experiment.imageExt);
                bdryFileName = sprintf('%s%s.%s',  Experiment.bdryPrefix, combinationName, Experiment.imageExt);
                cpFileName   = sprintf('%s%s.%s',  Experiment.cpPrefix,   combinationName, Experiment.dataExt);
                tableFileName= sprintf('results-%s.mat', combinationName);

                ftImgFilePath        = fullfile(imgFeatImDir,       ftFileName);
                ftImgColorFilePath   = fullfile(imgFeatImDirColor,  ftFileName);
                bdryImgFilePath      = fullfile(imgBdryDir,         bdryFileName);
                bdryImgPublishFilePath = fullfile(imgBdryPublishDir, bdryFileName);
                cpDataFilePath       = fullfile(imgCpDir,           cpFileName);
                tableDataFilePath    = fullfile(imgTablesDir,       tableFileName);

                % Verifica se o resultado parcial já existe
                if exist(tableDataFilePath, 'file') && Experiment.forceFtMaker == 0
                    % ---------------------------------------------------------
                    % Carrega resultados parciais
                    % ---------------------------------------------------------
                    load(tableDataFilePath, 'resultEntry');
                    
                    % Como não há coluna de dissimilarity no 'resultEntry',
                    % extraímos do nome do arquivo (SEM re-salvar no parcial).
                    [~, baseName, ~] = fileparts(tableDataFilePath);
                    tempName = strrep(baseName, 'results-',''); 
                    % Exemplo: "power-0.1-dCC-AVG-0.1-gauss-abs_diff-NoInv"
                    fieldsSplitted = split(tempName, '-');
                    % O penúltimo item é a dissimilaridade (antes de 'NoInv')
                    parsedDissimFunc = fieldsSplitted{end-1};
                    resultEntry.dissimilarityFunction = parsedDissimFunc; 
                    
                    % bestResidual
                    bestResidual = [resultEntry.precision, ...
                                    resultEntry.recall, ...
                                    resultEntry.Fmeasure];

                    tFeat = 0;
                    tBdry = 0;
                    tCp   = 0;

                else
                    % ---------------------------------------------------------
                    % Calcula "imgFeat", gera BD e comparação
                    % ---------------------------------------------------------
                    tic;
                    imgFeat = dCC(smImage, Experiment.tamW, F, ...
                                  @powerMeasure, Experiment.params);

                    if max(imgFeat(:)) > 0
                        imgFeat = imgFeat ./ max(imgFeat(:));
                    end
                    tFeat = toc;
                    % FUNÇÃO DE CANAIS DE CARACTERISTICAS FUSIONAR
                    % Boundary detection
                    tic;
                    [~, imgBdry] = getBoundaries(imgFeat, Experiment.p);
                    tBdry = toc;

                    % Comparison com ground truth
                    tic;
                    if Experiment.doCpMaker == 1
                        imgBdryBin = logical((imgBdry) ./ 255);
                        % Verifica se imgBdryBin ou gtImages são vazios
                        if isempty(imgBdryBin) || isempty(gtImages) || all(imgBdryBin(:) == 0)
                            res = [];
                            warning('Resulting array res is empty.');
                        else  
                            res = ComparisonResiduals(Experiment.matching, ...
                            imgBdryBin, gtImages, Experiment.matchingTolerance);
                        end
                    else
                        res = [];
                    end
                    tCp = toc;

                    % Extrai melhor residual
                    if exist('res', 'var') && ~isempty(res)
                        residuals = sortrows(res, size(res, 2), 'descend');
                        bestResidual = residuals(1, :);
                    else
                        bestResidual = [NaN, NaN, NaN];
                    end

                    % Armazena em resultEntry (parcial)
                    resultEntry = struct();
                    resultEntry.choquetType = choquetType;
                    resultEntry.tnorm = F;
                    resultEntry.measureName = measureType;
                    resultEntry.qValue = qValue;
                    resultEntry.precision = bestResidual(1);
                    resultEntry.recall = bestResidual(2);
                    resultEntry.Fmeasure = bestResidual(3);
                    % Não salvamos a dissimilaridade no parcial,
                    % conforme pedido: "Nas tabelas parciais não existe..."
                    % Ela continua só no nome do arquivo.

                    % Salva arquivo parcial
                    save(tableDataFilePath, 'resultEntry');

                    % Decide se salva as imagens
                    if resultEntry.Fmeasure >= Experiment.thres_plot
                        if Experiment.FtWriter
                            imwrite(imgFeat, ftImgFilePath);
                            % Versão colorida
                            imwrite(ind2rgb(gray2ind(imgFeat .^ 0.65, 256), parula(256)), ...
                                    ftImgColorFilePath);
                        end
                        if Experiment.BdryWriter
                            imwrite(255 - imgBdry, bdryImgFilePath);
                            imwrite(255 - imgBdry, bdryImgPublishFilePath);
                        end
                        if Experiment.CpWriter
                            save(cpDataFilePath, 'res');
                        end
                    end

                    % Aqui sim definimos a dissimilaridade na memória local 
                    resultEntry.dissimilarityFunction = currentDissim;
                end

                % Armazena no imgResults
                imgResults.results = [imgResults.results; resultEntry];

                % Tempo total
                thisT = tSmoo + tFeat + tBdry + tCp;
                totalT = totalT + thisT;

                % Mostra progresso
                if Experiment.verbose == 1
                    fprintf('\tProcess %d / %d, F-measure = %.4f\n', ...
                        idxRes, Experiment.numRes, bestResidual(3));
                end

                idxRes = idxRes + 1;

                currentStep = currentStep + 1;
                progress = currentStep / totalSteps;
                waitbar(progress, hWaitBar, sprintf('Processando: %.1f%% completo...', progress * 100));

            end
        end

        totalTall = totalTall + totalT;
        imgDone = imgDone + 1;

        % Adiciona resultados desta imagem ao quantitativo GERAL
        % Notar que "imgResults.results" agora contém a coluna
        %  "dissimilarityFunction" para cada entrada.
        quantitativeResults.images = [quantitativeResults.images; imgResults];
    end
end
% Fecha a barra de progresso
close(hWaitBar);
% -------------------------------------------------------------------------
% Ao final de tudo, salvamos o grande "quantitativeResults" consolidado.
% -------------------------------------------------------------------------
smoothingMethod = Experiment.smoothingMethod{1};
% Poderíamos nomear algo como "gauss_allDissim_quantitativeResults"
resultsFileName = sprintf('%s_allDissim_quantitativeResults.mat', smoothingMethod);
resultsFilePath = fullfile(Experiment.researchDataDir, resultsFileName);

save(resultsFilePath, 'quantitativeResults');

% -------------------------------------------------------------------------
% Monta tabela final e salva em CSV (com dissimilarityFunction)
% -------------------------------------------------------------------------
resultsTable = [];
for i = 1:length(quantitativeResults.images)
    imgName = quantitativeResults.images(i).name;
    imgResults = quantitativeResults.images(i).results;
    for j = 1:length(imgResults)
        result = imgResults(j);
        resultsTable = [resultsTable; {
            imgName, ...
            result.choquetType, ...
            result.tnorm, ...
            result.measureName, ...
            result.qValue, ...
            result.precision, ...
            result.recall, ...
            result.Fmeasure, ...
            result.dissimilarityFunction ...
        }];
    end
end

% Converte para table
resultsTable = cell2table(resultsTable, ...
    'VariableNames', {'Image', 'ChoquetType','Tnorm','MeasureName','QValue', ...
                      'Precision','Recall','Fmeasure','dissimilarityFunction'});

% Formatando para estilo brasileiro, trocando '.' por ',' em colunas numéricas
resultsTable.Precision = strrep(compose('%.4f', resultsTable.Precision), '.', ',');
resultsTable.Recall    = strrep(compose('%.4f', resultsTable.Recall), '.', ',');
resultsTable.Fmeasure  = strrep(compose('%.4f', resultsTable.Fmeasure), '.', ',');
resultsTable.QValue    = strrep(compose('%.2f', resultsTable.QValue), '.', ',');

% Salva CSV final (com ; e aspas)
csvFileName = sprintf('%s_allDissim_quantitativeResults.csv', smoothingMethod);
csvFilePath = fullfile(Experiment.researchDataDir, csvFileName);
writetable(resultsTable, csvFilePath, ...
    'Delimiter', ';', 'FileType', 'text', 'QuoteStrings', true);

fprintf('Experiment completed. \n');
fprintf('Quantitative results saved in:\n\t%s\n\tand\n\t%s\n', resultsFilePath, csvFilePath);
