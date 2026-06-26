%% runExperiment.m
% Launcher to execute the experiment with the 'dCC' function using t-norms
% and multiple dissimilarityFunctions.
% Agora é possível testar diferentes métodos de fusão dos canais (colorAgg).

%%% RODAR O EXPERIMENTO COMPLETO
% Clear the environment
clear all; close all; clc;

%% Configuração do sistema
OS_MODE = 'windows'; % Options: 'linux', 'mac', 'windows'
if strcmp(OS_MODE, 'linux')
    ROOT_FOLDER = '/home/lab/';
elseif strcmp(OS_MODE, 'mac')
    ROOT_FOLDER = '/Users/lab/Research/';
elseif strcmp(OS_MODE, 'windows')
    ROOT_FOLDER = 'C:/Users/Windows 11/Documents/EdgeDetection_Agg/UDED/'; %'C:/Users/Windows 11/Documents/EdgeDetection_Agg/Ensemble-Agg-ED/';
else
    error('Unknown OS_MODE [%s]', OS_MODE);
end

%% Parâmetros do experimento
Experiment.set = 'test';
Experiment.experimentName = 'dCCUDEDExperiment';  % Nome do experimento alterado
Experiment.databaseName = 'BSDS5full';

% Diretórios
Experiment.orgDir = [ROOT_FOLDER 'dataset/images/' Experiment.set '/'];      % Imagens originais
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

% Imagens a processar
Experiment.imagesRange = [1 200]; % Ajuste conforme necessário

% Cria os diretórios necessários
dirsToCreate = {Experiment.researchDataDir, Experiment.publishDataDir, Experiment.smDir, ...
                Experiment.featImDir, Experiment.featImDirColor, Experiment.bdryDir, ...
                Experiment.bdryPublishDir, Experiment.cpDir, Experiment.plotsDir, Experiment.tablesDir};
for i = 1:length(dirsToCreate)
    if ~exist(dirsToCreate{i},'dir')
        mkdir(dirsToCreate{i});
    end
end

% Prefixos e extensões
Experiment.smPrefix = 'sm-';
Experiment.ftPrefix = 'ft-';
Experiment.bdryPrefix = 'bdry-';
Experiment.cpPrefix = 'cp-';
Experiment.imageExt = 'png';
Experiment.orgImagesExt = 'png';
Experiment.dataExt = 'mat';

% Flags de gravação
Experiment.SmWriter = 1;
Experiment.FtWriter = 1;
Experiment.BdryWriter = 1;
Experiment.CpWriter = 1;
Experiment.doCpMaker = 1;

% Force reprocessing
Experiment.forceSmMaker = 0;
Experiment.forceFtMaker = 0;
Experiment.forceBdryMaker = 0;
Experiment.forceCpMaker = 0;

Experiment.verbose = 1;

% Threshold para salvar imagens
Experiment.thres_plot = 0.75;

% Parâmetros para smoothing
Experiment.grav.iterations = 50;
Experiment.grav.minDistInfFactor = 0.02;
Experiment.grav.gConst = 0.05;
Experiment.grav.colorFactor = 70;
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

% Measures e t-norms
Experiment.config.measure = {'power'};
Experiment.params.measure.power.q = [0.1]; % Pode testar com 0.1, 0.2, 1 etc.
Experiment.params.Sigma = 2;

% Lista de t-norms (no exemplo, apenas 'CF' é usado)
Experiment.config.F = {'dCC', {'min','prod','lukasiewicz','hamacher','DP',...
                                 'OB','OmM','ODiv','GM','HM','sine','CF','CL',...
                                 'AVG','RS','GL','FBPC','FNA','FNA2','FIM','FIP'}, {}};
%Experiment.config.F = {'dCC', {'CF','FBPC'}, {}};

% Lista de dissimilaridades a testar
%Experiment.config.dissimList = {'restricted_dissimilarity_4'}; %'restricted_dissimilarity_1','restricted_dissimilarity_2',...'restricted_dissimilarity_3',
Experiment.config.dissimList = {'abs_diff', 'sqrt_abs_diff', 'diff_square', ... 
     'sqrt_abs_abs_diff', 'abs_diff_squares','diff_sqrt_square'};
%Experiment.config.dissimList = {'abs_diff'};
% Parâmetros adicionais
Experiment.tamW = [3 3];
Experiment.smoothingMethod = {'gauss'}; % Opções: 'gauss', 'grav', 'mshift', ...
Experiment.gauss.sigma = 2;
Experiment.p = 0.35;
Experiment.map = gray(256);
Experiment.matching = 'ejBCM-F';
Experiment.matchingTolerance = 0.0075;%0.025;

% <== NOVO: Define os métodos de fusão dos canais de cor como lista.
% Se a lista estiver vazia ou a imagem não tiver 3 canais, será feito em grayscale.
Experiment.colorAgg = {'SqSum','max','mean'}; %'SqSum','max','mean'
% Caso queira testar somente em grayscale, basta definir:
% Experiment.colorAgg = {};

% Parâmetros da measure
Experiment.params.measure.tam = prod(Experiment.tamW) - 1;

% Prepara o nome completo das measures de power
if ismember('power', Experiment.config.measure)
    mName = cell(1, length(Experiment.params.measure.power.q));
    for idxQ = 1:length(Experiment.params.measure.power.q)
        mName{1, idxQ} = ['power-' num2str(Experiment.params.measure.power.q(idxQ))];
    end
    idxPower = find(~cellfun('isempty', strfind(Experiment.config.measure, 'power')));
    Experiment.config.measure = [Experiment.config.measure(idxPower) Experiment.config.measure(1:end ~= idxPower)];
    Experiment.config.measureComplete = [mName Experiment.config.measure(1:end ~= idxPower)];
else
    Experiment.config.measureComplete = Experiment.config.measure;
end

% Prepara a lista de funções (Choquet / T-norms)
Experiment.funcList = {};
for idxChoquetType = 1:size(Experiment.config.F,1)
    choquetType = Experiment.config.F{idxChoquetType,1};
    if ismember(choquetType, {'CTM','CC','dCC'})
        numTNorms = size(Experiment.config.F{idxChoquetType,2},2);
        choquetTypeCell = repmat({choquetType}, [numTNorms,1]);
        tNorms = Experiment.config.F{idxChoquetType,2}';
        dashCells = repmat({'-'}, [numTNorms,1]);
        Experiment.funcList = [Experiment.funcList; choquetTypeCell, tNorms, dashCells];
    else
        % Outros tipos, se houver...
    end
end

% Número de resultados esperados por imagem/dissimilarity
Experiment.numRes = size(Experiment.config.F{1,2},2) * length(Experiment.params.measure.power.q);

% Carrega lista de imagens
imagesList = dir(fullfile(Experiment.orgDir, ['*.' Experiment.orgImagesExt]));

fprintf('\n------\n All In One Maker (aioMaker)\n------\n');

% Índices de imagens a processar
imagesFrom = Experiment.imagesRange(1);
imagesTo = min(Experiment.imagesRange(2), length(imagesList));

%% Configuração da barra de progresso
numDissimilarities = length(Experiment.config.dissimList);
numTNorms = size(Experiment.config.F{1,2},2);
numMeasures = length(Experiment.params.measure.power.q);
numImages = imagesTo - imagesFrom + 1;
totalSteps = numDissimilarities * numTNorms * numMeasures * numImages;
currentStep = 0;
hWaitBar = waitbar(0, 'Iniciando processamento...', 'Name', 'Progresso Geral');

%% Estrutura para armazenar resultados quantitativos
quantitativeResults = struct('images', []);
totalTall = 0;
imgDone = 0;

%% Loop principal: para cada dissimilaridade
for idxD = 1:length(Experiment.config.dissimList)
    
    currentDissim = Experiment.config.dissimList{idxD};
    Experiment.params.dissimilarityFunction = currentDissim; 

    %% Para cada imagem
    for imgIdx = imagesFrom:imagesTo
        
        fullImageName = imagesList(imgIdx).name;
        rawImageName = regexprep(fullImageName, strcat('.',Experiment.orgImagesExt), '');
        imagePath = fullfile(Experiment.orgDir, fullImageName);
        fprintf('\nStarting image %d (%s) with dissimilarity=%s...\n', imgIdx, rawImageName, currentDissim);
        totalT = 0; 
        img = imread(imagePath);
        % NÃO converte para grayscale; trabalha com os canais originais
        img = double(img) ./ 255;
        
        %% Smoothing
        smoothingMethod = Experiment.smoothingMethod{1};
        config = num2str(Experiment.gauss.sigma);
        
        % Cria subpastas para os resultados desta imagem
        imgSmDir         = fullfile(Experiment.smDir, rawImageName);
        imgFeatImDir     = fullfile(Experiment.featImDir, rawImageName);
        imgFeatImDirColor= fullfile(Experiment.featImDirColor, rawImageName);
        imgBdryDir       = fullfile(Experiment.bdryDir, rawImageName);
        imgBdryPublishDir= fullfile(Experiment.bdryPublishDir, rawImageName);
        imgCpDir         = fullfile(Experiment.cpDir, rawImageName);
        imgTablesDir     = fullfile(Experiment.tablesDir, rawImageName);
        dirsToCreateImg = {imgSmDir, imgFeatImDir, imgFeatImDirColor, imgBdryDir, imgBdryPublishDir, imgCpDir, imgTablesDir};
        for i = 1:length(dirsToCreateImg)
            if ~exist(dirsToCreateImg{i},'dir')
                mkdir(dirsToCreateImg{i});
            end
        end
        
        smFileName = sprintf('%s%s-%s-[%s].%s', Experiment.smPrefix, rawImageName, smoothingMethod, config, Experiment.imageExt);
        smFilePath = fullfile(imgSmDir, smFileName);
        
        tic;
        if ~exist(smFilePath, 'file') || Experiment.forceSmMaker == 1
            if strcmp(smoothingMethod, 'gauss')
                smImage = imgaussfilt(img, Experiment.gauss.sigma);
            elseif strcmp(smoothingMethod, 'mshift')
                smImage = imSmoother(img, 'mshift');
            elseif strcmp(smoothingMethod, 'grav')
                [smImage, ~] = gravitationalSmoothing(img, Experiment.grav.iterations, Experiment.grav);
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
        % Inicializa estrutura de resultados para esta imagem
        imgResults = struct();
        imgResults.name = rawImageName;
        imgResults.results = [];
        
        %% Loop sobre as combinações (Choquet type e t-norms)
        for idxFunc = 1:size(Experiment.funcList,1)
            choquetType = Experiment.funcList{idxFunc,1};
            F = Experiment.funcList{idxFunc,2}; % t-norm (por exemplo, 'CF')
            
            %% Loop sobre as medidas (ex.: power-qValue)
            for idxMeasure = 1:length(Experiment.config.measureComplete)
                measureType = Experiment.config.measureComplete{idxMeasure};
                qValue = Experiment.params.measure.power.q(idxMeasure);
                mW = powerMeasure(Experiment.params.measure.tam+1, qValue)';
                
                %%% Se a imagem é colorida E existem métodos de fusão definidos,
                %%% processa cada colorAgg; caso contrário, faz grayscale.
                if (size(smImage,3)==3) && isfield(Experiment,'colorAgg') && ~isempty(Experiment.colorAgg)
                    % Calcula os mapas de características para cada canal (apenas uma vez)
                    tic;
                    imgFeatTemp = [];
                    for c = 1:size(smImage,3)
                        feat_channel = dCC(smImage(:,:,c), Experiment.tamW, F, @powerMeasure, Experiment.params);
                        if max(feat_channel(:)) > 0
                            feat_channel = feat_channel ./ max(feat_channel(:));
                        end
                        imgFeatTemp(:,:,c) = feat_channel;
                    end
                    tFeat = toc;
                    
                    % Loop sobre cada método de fusão de canais
                    for idxColorAgg = 1:length(Experiment.colorAgg)
                        currentColorAgg = Experiment.colorAgg{idxColorAgg};
                        
                        % Fusão dos canais conforme o método atual
                        if strcmp(currentColorAgg, 'SqSum')
                            imgFeatFused = sqrt(sum(imgFeatTemp.^2,3));
                        elseif strcmp(currentColorAgg, 'max')
                            imgFeatFused = max(imgFeatTemp,[],3);
                        elseif strcmp(currentColorAgg, 'mean')
                            imgFeatFused = mean(imgFeatTemp,3);
                        else
                            error('Unknown colorAgg method: %s', currentColorAgg);
                        end
                        % Normaliza para garantir que os valores estejam em [0,1]
                        if max(imgFeatFused(:)) > 1
                            imgFeatFused = imgFeatFused ./ max(imgFeatFused(:));
                        end
                        
                        %% Monta os nomes dos arquivos incluindo o método colorAgg
                        combinationName = sprintf('%s-%s-%s-%s-%s-%s-%s-%s', ...
                            measureType, choquetType, F, num2str(qValue), smoothingMethod, currentDissim, currentColorAgg, 'NoInv');
                        ftFileName    = sprintf('%s%s.%s', Experiment.ftPrefix, combinationName, Experiment.imageExt);
                        bdryFileName  = sprintf('%s%s.%s', Experiment.bdryPrefix, combinationName, Experiment.imageExt);
                        cpFileName    = sprintf('%s%s.%s', Experiment.cpPrefix, combinationName, Experiment.dataExt);
                        tableFileName = sprintf('results-%s.mat', combinationName);
                        
                        ftImgFilePath         = fullfile(imgFeatImDir, ftFileName);
                        ftImgColorFilePath    = fullfile(imgFeatImDirColor, ftFileName);
                        bdryImgFilePath       = fullfile(imgBdryDir, bdryFileName);
                        bdryImgPublishFilePath= fullfile(imgBdryPublishDir, bdryFileName);
                        cpDataFilePath        = fullfile(imgCpDir, cpFileName);
                        tableDataFilePath     = fullfile(imgTablesDir, tableFileName);
                        
                        % Se o arquivo parcial já existe, carrega os resultados
                        if exist(tableDataFilePath, 'file') && Experiment.forceFtMaker==0
                            load(tableDataFilePath, 'resultEntry');
                            % (A extração do nome é feita apenas para manter compatibilidade)
                            [~, baseName, ~] = fileparts(tableDataFilePath);
                            tempName = strrep(baseName, 'results-','');
                            fieldsSplitted = split(tempName, '-');
                            % Aqui a dissimilaridade já está em currentDissim
                            resultEntry.dissimilarityFunction = currentDissim;
                            bestResidual = [resultEntry.precision, resultEntry.recall, resultEntry.Fmeasure];
                            tFeatLocal = 0; tBdry = 0; tCp = 0;
                        else
                            % Detecção de bordas a partir do mapa de características fundido
                            tic;
                            [~, imgBdry] = getBoundaries(imgFeatFused, Experiment.p);
                            tBdry = toc;
                            
                            % Comparação com o ground truth (se doCpMaker estiver ativo)
                            tic;
                            if Experiment.doCpMaker==1
                                imgBdryBin = logical(imgBdry ./ 255);
                                if isempty(imgBdryBin) || isempty(gtImages) || all(imgBdryBin(:)==0)
                                    res = [];
                                    warning('Resulting array res is empty.');
                                else
                                    res = ComparisonResiduals(Experiment.matching, imgBdryBin, gtImages, Experiment.matchingTolerance);
                                end
                            else
                                res = [];
                            end
                            tCp = toc;
                            
                            if exist('res','var') && ~isempty(res)
                                residuals = sortrows(res, size(res,2), 'descend');
                                bestResidual = residuals(1,:);
                            else
                                bestResidual = [NaN, NaN, NaN];
                            end
                            
                            % Cria o registro parcial
                            resultEntry = struct();
                            resultEntry.choquetType = choquetType;
                            resultEntry.tnorm = F;
                            resultEntry.measureName = measureType;
                            resultEntry.qValue = qValue;
                            resultEntry.precision = bestResidual(1);
                            resultEntry.recall = bestResidual(2);
                            resultEntry.Fmeasure = bestResidual(3);
                        end
                        
                        % Registra o método de fusão utilizado nesta combinação
                        resultEntry.colorAgg = currentColorAgg;
                        % A dissimilaridade continua sendo definida pelo nome do arquivo
                        resultEntry.dissimilarityFunction = currentDissim;
                        
                        % Salva os resultados parciais
                        save(tableDataFilePath, 'resultEntry');
                        
                        % Se a qualidade for alta o suficiente, salva as imagens
                        if resultEntry.Fmeasure >= Experiment.thres_plot
                            % Se as imagens foram computadas agora (variáveis definidas) então as salva;
                            % caso contrário, assume-se que elas já foram salvas anteriormente.
                            if Experiment.FtWriter && exist('imgFeatFused','var')
                                imwrite(imgFeatFused, ftImgFilePath);
                                imwrite(ind2rgb(gray2ind(imgFeatFused .^ 0.65, 256), parula(256)), ftImgColorFilePath);
                            end
                            if Experiment.BdryWriter && exist('imgBdry','var')
                                imwrite(255 - imgBdry, bdryImgFilePath);
                                imwrite(255 - imgBdry, bdryImgPublishFilePath);
                            end
                            if Experiment.CpWriter && exist('res','var')
                                save(cpDataFilePath, 'res');
                            end
                        end
                        % Armazena o resultado nesta imagem
                        imgResults.results = [imgResults.results; resultEntry];
                        thisT = tSmoo + tFeat + tBdry + tCp;
                        totalT = totalT + thisT;
                        fprintf('\tProcess %d / %d, F-measure = %.4f (colorAgg = %s)\n', idxRes, Experiment.numRes, bestResidual(3), currentColorAgg);
                        idxRes = idxRes + 1;
                        currentStep = currentStep + 1;
                        progress = currentStep / totalSteps;
                        waitbar(progress, hWaitBar, sprintf('Processando: %.1f%% completo...', progress*100));
                    end
                    clear imgFeatTemp;
                else
                    % Caso a imagem não seja colorida ou Experiment.colorAgg não esteja definido: processamento grayscale.
                    % Define o método de fusão como 'grayscale'
                    currentColorAgg = 'grayscale';
                    combinationName = sprintf('%s-%s-%s-%s-%s-%s-%s-%s', ...
                        measureType, choquetType, F, num2str(qValue), smoothingMethod, currentDissim, currentColorAgg, 'NoInv');
                    ftFileName    = sprintf('%s%s.%s', Experiment.ftPrefix, combinationName, Experiment.imageExt);
                    bdryFileName  = sprintf('%s%s.%s', Experiment.bdryPrefix, combinationName, Experiment.imageExt);
                    cpFileName    = sprintf('%s%s.%s', Experiment.cpPrefix, combinationName, Experiment.dataExt);
                    tableFileName = sprintf('results-%s.mat', combinationName);
                    
                    ftImgFilePath         = fullfile(imgFeatImDir, ftFileName);
                    ftImgColorFilePath    = fullfile(imgFeatImDirColor, ftFileName);
                    bdryImgFilePath       = fullfile(imgBdryDir, bdryFileName);
                    bdryImgPublishFilePath= fullfile(imgBdryPublishDir, bdryFileName);
                    cpDataFilePath        = fullfile(imgCpDir, cpFileName);
                    tableDataFilePath     = fullfile(imgTablesDir, tableFileName);
                    
                    tic;
                    imgFeat = dCC(smImage, Experiment.tamW, F, @powerMeasure, Experiment.params);
                    if max(imgFeat(:)) > 0
                        imgFeat = imgFeat ./ max(imgFeat(:));
                    end
                    imgFeatFused = imgFeat;
                    tFeat = toc;
                    
                    tic;
                    [~, imgBdry] = getBoundaries(imgFeatFused, Experiment.p);
                    tBdry = toc;
                    
                    tic;
                    if Experiment.doCpMaker==1
                        imgBdryBin = logical(imgBdry ./ 255);
                        if isempty(imgBdryBin) || isempty(gtImages) || all(imgBdryBin(:)==0)
                            res = [];
                            %warning('Resulting array res is empty.');
                        else
                            res = ComparisonResiduals(Experiment.matching, imgBdryBin, gtImages, Experiment.matchingTolerance);
                        end
                    else
                        res = [];
                    end
                    tCp = toc;
                    
                    if exist(tableDataFilePath, 'file') && Experiment.forceFtMaker==0
                        load(tableDataFilePath, 'resultEntry');
                        [~, baseName, ~] = fileparts(tableDataFilePath);
                        tempName = strrep(baseName, 'results-','');
                        fieldsSplitted = split(tempName, '-');
                        resultEntry.dissimilarityFunction = currentDissim;
                        bestResidual = [resultEntry.precision, resultEntry.recall, resultEntry.Fmeasure];
                        tFeatLocal = 0; tBdry = 0; tCp = 0;
                    else
                        if exist('res','var') && ~isempty(res)
                            residuals = sortrows(res, size(res,2), 'descend');
                            bestResidual = residuals(1,:);
                        else
                            bestResidual = [NaN, NaN, NaN];
                        end
                        resultEntry = struct();
                        resultEntry.choquetType = choquetType;
                        resultEntry.tnorm = F;
                        resultEntry.measureName = measureType;
                        resultEntry.qValue = qValue;
                        resultEntry.precision = bestResidual(1);
                        resultEntry.recall = bestResidual(2);
                        resultEntry.Fmeasure = bestResidual(3);
                    end
                    resultEntry.colorAgg = currentColorAgg;
                    save(tableDataFilePath, 'resultEntry');
                    if resultEntry.Fmeasure >= Experiment.thres_plot
                        if Experiment.FtWriter
                            imwrite(imgFeatFused, ftImgFilePath);
                            imwrite(ind2rgb(gray2ind(imgFeatFused.^0.65,256), parula(256)), ftImgColorFilePath);
                        end
                        if Experiment.BdryWriter
                            imwrite(255-imgBdry, bdryImgFilePath);
                            imwrite(255-imgBdry, bdryImgPublishFilePath);
                        end
                        if Experiment.CpWriter
                            save(cpDataFilePath, 'res');
                        end
                    end
                    resultEntry.dissimilarityFunction = currentDissim;
                    imgResults.results = [imgResults.results; resultEntry];
                    totalT = totalT + (tSmoo + tFeat + tBdry + tCp);
                    fprintf('\tProcess %d / %d, F-measure = %.4f (colorAgg = grayscale)\n', idxRes, Experiment.numRes, bestResidual(3));
                    idxRes = idxRes + 1;
                    currentStep = currentStep + 1;
                    progress = currentStep / totalSteps;
                    waitbar(progress, hWaitBar, sprintf('Processando: %.1f%% completo...', progress*100));
                end
                
            end
        end
        
        totalTall = totalTall + totalT;
        imgDone = imgDone + 1;
        quantitativeResults.images = [quantitativeResults.images; imgResults];
    end
end

close(hWaitBar);

%% Salvando o quantitativeResults consolidado
smoothingMethod = Experiment.smoothingMethod{1};
resultsFileName = sprintf('%s_allDissim_quantitativeResults.mat', smoothingMethod);
resultsFilePath = fullfile(Experiment.researchDataDir, resultsFileName);
save(resultsFilePath, 'quantitativeResults');

%% Monta tabela final e salva em CSV (incluindo a coluna "ColorAgg")
resultsTable = [];
for i = 1:length(quantitativeResults.images)
    imgName = quantitativeResults.images(i).name;
    imgResults = quantitativeResults.images(i).results;
    for j = 1:length(imgResults)
        result = imgResults(j);
        resultsTable = [resultsTable; {...
            imgName, ...
            result.choquetType, ...
            result.tnorm, ...
            result.measureName, ...
            result.qValue, ...
            result.precision, ...
            result.recall, ...
            result.Fmeasure, ...
            result.dissimilarityFunction, ...
            result.colorAgg ...
        }];
    end
end

% Converte para tabela, adicionando a nova coluna "ColorAgg"
resultsTable = cell2table(resultsTable, 'VariableNames', ...
    {'Image','ChoquetType','Tnorm','MeasureName','QValue','Precision','Recall','Fmeasure','dissimilarityFunction','ColorAgg'});

% Formata números para estilo brasileiro
resultsTable.Precision = strrep(compose('%.4f', resultsTable.Precision),'.',',');
resultsTable.Recall    = strrep(compose('%.4f', resultsTable.Recall),'.',',');
resultsTable.Fmeasure  = strrep(compose('%.4f', resultsTable.Fmeasure),'.',',');
resultsTable.QValue    = strrep(compose('%.2f', resultsTable.QValue),'.',',');

% Salva o CSV final
csvFileName = sprintf('%s_allDissim_quantitativeResults.csv', smoothingMethod);
csvFilePath = fullfile(Experiment.researchDataDir, csvFileName);
writetable(resultsTable, csvFilePath, 'Delimiter', ';', 'FileType', 'text', 'QuoteStrings', true);

fprintf('Experiment completed. \n');
fprintf('Quantitative results saved in:\n\t%s\n\tand\n\t%s\n', resultsFilePath, csvFilePath);
