function res = Diss(x, y, F)

    % ------- (I) Dissimilitudes
    % 1. | x - y |
    if strcmp(F, 'abs_diff')
        res = bsxfun(@minus, x, y);
        res = abs(res);

    % 2. (x - y)^2
    elseif strcmp(F, 'diff_square')
        res = bsxfun(@minus, x, y);
        res = res.^2;

    % 3. sqrt(| x - y |)
    elseif strcmp(F, 'sqrt_abs_diff')
        res = bsxfun(@minus, x, y);
        res = sqrt(abs(res));

    % 4. sqrt(| x | - | y |)
    elseif strcmp(F, 'sqrt_abs_abs_diff')
        res = bsxfun(@minus, abs(x), abs(y));
        res = sqrt(abs(res));

    % 5. | x^2 - y^2 |
    elseif strcmp(F, 'abs_diff_squares')
        res = bsxfun(@minus, x.^2, y.^2);
        res = abs(res);

    % 6. (sqrt(x) - sqrt(y))^2
    elseif strcmp(F, 'diff_sqrt_square')
        res = bsxfun(@minus, sqrt(x), sqrt(y));
        res = res.^2;
    
    % 7. (sqrt(x) - sqrt(y))^(1/2)
    elseif strcmp(F, 'diff_sqrt_sqrt')
        res = bsxfun(@minus, sqrt(x), sqrt(y));
        res = sqrt(res);

    % ------- (II) Novas dissimilitudes baseadas na imagem -------
    
    % 8. 1 - min(x, y) / max(x, y)
    elseif strcmp(F, 'restricted_dissimilarity_1')
    if any(x(:) == 0) && any(y(:) == 0) 
        res = 1; 
    else
        res = 1 - (min(x, y) ./ max(x, y));
    end

    
    % 9. (1 - sqrt(1 - |x - y|))^2
    elseif strcmp(F, 'restricted_dissimilarity_2')
        res = (1 - sqrt(1 - abs(bsxfun(@minus, x, y)))).^2;
    
    % 10. (max(x, y) - min(x, y)) / (max(x, y) + min(x, y))
    elseif strcmp(F, 'restricted_dissimilarity_3')
        res = (max(x, y) - min(x, y)) ./ (max(x, y) + min(x, y));
    
    % 11. max(x - y, y - x)
    elseif strcmp(F, 'restricted_dissimilarity_4')
        res = max(bsxfun(@minus, x, y), bsxfun(@minus, y, x));

    % Caso o parâmetro F não corresponda a nenhuma operação definida
    else
        error('Operação não definida');
    end
end
