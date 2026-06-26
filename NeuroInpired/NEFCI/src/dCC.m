function [imgFeat] = dCC(img, tamW, F, measureFunc, params)
    % Função para implementar o método de agregação 'dCC'
    % img: imagem de entrada
    % tamW: tamanho da janela [altura, largura]
    % F: função de agregação (t-norma)
    % measureFunc: função de medida
    % params: estrutura contendo parâmetros adicionais ('Sigma', 'dissimilarityFunction', etc.)

    % Verificar se 'Sigma' está definido em 'params'
    if isfield(params, 'Sigma')
        Sigma = params.Sigma;
    else
        error('Parâmetro "Sigma" não definido em "params".');
    end

    % Aplicar suavização Gaussiana
    %img = gaussianSmooth(img, Sigma);

    % Preencher a imagem com reflexão simétrica
    imgP = padarray(img, [floor(tamW(1)/2), floor(tamW(2)/2)], 'symmetric');

    % Extrair janelas deslizantes 3D
    [~, imgPwin] = im2col_3D_sliding_v1(imgP, tamW, [1, 1]);

    % Remover o pixel central de cada janela
    centerIdx = ceil(size(imgPwin, 1)/2);
    imgPwin(centerIdx, :, :, :) = [];

    % Calcular as diferenças absolutas entre o pixel central e os vizinhos
    imgCenter = reshape(img, 1, size(img, 1), size(img, 2));
    imgDiff = abs(bsxfun(@minus, imgPwin, imgCenter));

    % Ordenar as diferenças em ordem ascendente
    imgPwinOrd = sort(imgDiff, 1, 'ascend');

    N = size(imgPwinOrd, 1);  % Número de vizinhos (excluindo o pixel central)
    params.tam = N;           % Atualizar o parâmetro 'tam' em 'params'

    % Calcular as medidas (pesos)
    m_full = measureFunc(N, params.measure.power.q);  % 'm_full' é um vetor de pesos
    % m_full é de tamanho [1, N]
    m_full = m_full(1, :);  % Garantir que m_full seja um vetor linha de tamanho N

    % Preparar pesos para Fx_i e Fx_i_minus1
    m_i = m_full(2:N);          % Pesos correspondentes aos índices 2:N
    m_i_minus1 = m_full(1:N-1); % Pesos correspondentes aos índices 1:N-1

    % Ajustar dimensões de m_i e m_i_minus1 para compatibilidade
    m_i = reshape(m_i, [N-1, 1, 1]);
    m_i_minus1 = reshape(m_i_minus1, [N-1, 1, 1]);

    % Replicar m_i e m_i_minus1 ao longo das dimensões necessárias
    numPixels = size(imgPwinOrd, 2) * size(imgPwinOrd, 3);
    m_i = repmat(m_i, [1, numPixels, 1]);
    m_i = reshape(m_i, [N-1, size(imgPwinOrd, 2), size(imgPwinOrd, 3)]);
    m_i_minus1 = repmat(m_i_minus1, [1, numPixels, 1]);
    m_i_minus1 = reshape(m_i_minus1, [N-1, size(imgPwinOrd, 2), size(imgPwinOrd, 3)]);

    % Verificar se a função de dissimilaridade está definida em 'params'
    if isfield(params, 'dissimilarityFunction')
        dissimilarityFunction = params.dissimilarityFunction;
    else
        error('Parâmetro "dissimilarityFunction" não definido em "params".');
    end

    % Aplicar a função de agregação F nos valores ordenados
    try
        Fx_i = Fagg(imgPwinOrd(2:N, :, :), m_i, F);
        Fx_i_minus1 = Fagg(imgPwinOrd(1:N-1, :, :), m_i_minus1, F);
    catch ME
        error('Erro crítico em Fagg: %s. Verifique os tamanhos dos arrays de entrada.', ME.message);
    end
    
    % Erro provavelmente é aqui!
    % Calcular as dissimilaridades entre F(x_i, A) e F(x_{i-1}, A)
    dissValues = Diss(Fx_i, Fx_i_minus1, dissimilarityFunction);

    % Somar as dissimilaridades e adicionar o menor valor ordenado
    res = min(1, imgPwinOrd(1, :, :) + sum(dissValues, 1));

    % Normalizar o resultado
    imgFeat = squeeze(res);
    imgFeat = imgFeat ./ max(imgFeat(:));

end
