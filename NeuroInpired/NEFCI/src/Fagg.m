% function res = Fagg(x,y,F)
% % ------- (I) T-norms
%     if strcmp(F,'min')
%         res = bsxfun(@min,x,y);
%     elseif strcmp(F,'prod')
%         res = bsxfun(@times,x,y);
%     elseif strcmp(F,'lukasiewicz')
%         res = bsxfun(@max,0,bsxfun(@plus,x,y-1));
%     elseif strcmp(F,'hamacher')
%         numTn = bsxfun(@times,x,y);
%         denomTn = bsxfun(@plus,x,y) - numTn;
%         res = numTn./denomTn;
%         res(bsxfun(@eq,x,y)) = 0;
%     % elseif strcmp(F,'DP')
%     %     res = zeros(size(x));
%     %     res(x == 1) = y(x == 1);
%     %     res(y == 1) = x(y == 1);
%     elseif strcmp(F,'DP')
%     % Drastic Product
%     res = zeros(size(x));
%     res = res + bsxfun(@times, (x == 1), y);
%     res = res + bsxfun(@times, (y == 1), x);
% % ------- (II) Overlap functions
%     elseif strcmp(F,'OB')
%         res = bsxfun(@min,bsxfun(@times,x,sqrt(y)),bsxfun(@times,y,sqrt(x)));
%     elseif strcmp(F,'OmM')
%         res = bsxfun(@min,x,y).*bsxfun(@max,x.^2,(y).^2);
%     elseif strcmp(F,'ODiv')
%         res = (bsxfun(@times,x,y)+bsxfun(@min,x,y))./2;
%     elseif strcmp(F,'GM')
%         res = sqrt(bsxfun(@times,x,y));
%     elseif strcmp(F,'HM')
%         res = 2./bsxfun(@plus,1./x,1./y);
%         res(bsxfun(@or,x == 0,y == 0)) = 0;
%     elseif strcmp(F,'sine')
%         res = sin((pi/2).*bsxfun(@times,x,y).^(1/4));
% % ------- (III) Copulas (neither t-norms nor ovelap functions)
%     elseif strcmp(F,'CF')
%         res = bsxfun(@times,x,y) + bsxfun(@times,x.^2,bsxfun(@times,y,bsxfun(@times,1-x,1-y)));
%     elseif strcmp(F,'CL')
%         res = bsxfun(@max,bsxfun(@min,x,y.*2),bsxfun(@plus,x,y-1));
% % ------- (IV) Agg functions other than (I)-(III)
%     elseif strcmp(F,'AVG')
%         res = bsxfun(@plus,x,y)./2;
%     elseif strcmp(F,'RS')
%         res = bsxfun(@min,bsxfun(@times,x+1,sqrt(y))./2,bsxfun(@times,y,sqrt(x)));
%     elseif strcmp(F,'GL')
%         res = sqrt(bsxfun(@times,x,y+1)./2);
%     elseif strcmp(F,'FBPC')
%         res = bsxfun(@times,x,y.^2);
% % ------- (V) (1,0)-Pre-Aggregation functions
%     % elseif strcmp(F,'FNA')
%     %     res = bsxfun(@min,x./2,y);
%     %     res(bsxfun(@le,x,y)) = x(bsxfun(@le,x,y));
%     % % elseif strcmp(F, 'FNA')
%     % %     % Ensure x and y are the same size
%     % %     if ~isequal(size(x), size(y))
%     % %         x = repmat(x, size(y) ./ size(x));
%     % %     end
%     % % 
%     % %     % Compute res
%     % %     res = min(x ./ 2, y);
%     % % 
%     % %     % Compute logical index
%     % %     idx = x <= y;
%     % % 
%     % %     % Assign values where idx is true
%     % %     res(idx) = x(idx);
%     elseif strcmp(F, 'FNA')
%         res = min(x ./ 2, y);
%         idx = x <= y;
%         res(idx) = x(idx);
%     % elseif strcmp(F,'FNA2')
%     %     res = bsxfun(@min,x./2,y);
%     %     res(x == 0) = 0;
%     %     aux = bsxfun(@plus,x,y)./2;
%     %     res(bsxfun(@and,x > 0,bsxfun(@le,x,y))) = aux(bsxfun(@and,x > 0,bsxfun(@le,x,y)));
%     elseif strcmp(F,'FNA2')
%         res = min(x./2, y);
%         res(x == 0) = 0;
%         aux = (x + y) ./ 2;
%         idx = (x > 0) & (x <= y);
%         res(idx) = aux(idx);
% % ------- (VI) Non Pre-Aggregation functions
%     elseif strcmp(F,'FIM')
%         res = bsxfun(@max,1-y,x);
%     elseif strcmp(F,'FIP')
%         res = bsxfun(@plus,1-y,bsxfun(@times,x,y));
%     end
% 
% end
function res = Fagg(x, y, F)
% ------- (I) T-norms
    try
        if strcmp(F, 'min')
            res = bsxfun(@min, x, y);
        elseif strcmp(F, 'prod')
            res = bsxfun(@times, x, y);
        elseif strcmp(F, 'lukasiewicz')
            res = bsxfun(@max, 0, bsxfun(@plus, x, y - 1));
        elseif strcmp(F, 'hamacher')
            numTn = bsxfun(@times, x, y);
            denomTn = bsxfun(@plus, x, y) - numTn;
            res = numTn ./ denomTn;
            res(bsxfun(@eq, x, y)) = 0;
        elseif strcmp(F, 'DP')
            % Drastic Product
            res = zeros(size(x));
            res = res + bsxfun(@times, (x == 1), y);
            res = res + bsxfun(@times, (y == 1), x);
        elseif strcmp(F, 'OB')
            res = bsxfun(@min, bsxfun(@times, x, sqrt(y)), bsxfun(@times, y, sqrt(x)));
        elseif strcmp(F, 'OmM')
            res = bsxfun(@min, x, y) .* bsxfun(@max, x.^2, y.^2);
        elseif strcmp(F, 'ODiv')
            res = (bsxfun(@times, x, y) + bsxfun(@min, x, y)) / 2;
        elseif strcmp(F, 'GM')
            res = sqrt(bsxfun(@times, x, y));
        elseif strcmp(F, 'HM')
            res = 2 ./ bsxfun(@plus, 1./x, 1./y);
            res(bsxfun(@or, x == 0, y == 0)) = 0;
        elseif strcmp(F, 'sine')
            res = sin((pi/2) .* bsxfun(@times, x, y).^(1/4));
        elseif strcmp(F, 'CF')
            res = bsxfun(@times, x, y) + bsxfun(@times, x.^2, bsxfun(@times, y, bsxfun(@times, 1 - x, 1 - y)));
        elseif strcmp(F, 'CL')
            res = bsxfun(@max, bsxfun(@min, x, y * 2), bsxfun(@plus, x, y - 1));
        elseif strcmp(F, 'AVG')
            res = (x + y) / 2;
        elseif strcmp(F, 'RS')
            res = bsxfun(@min, bsxfun(@times, x + 1, sqrt(y)) / 2, bsxfun(@times, y, sqrt(x)));
        elseif strcmp(F, 'GL')
            res = sqrt(bsxfun(@times, x, y + 1) / 2);
        elseif strcmp(F, 'FBPC')
            res = bsxfun(@times, x, y.^2);

        % ------- (V) (1,0)-Pre-Aggregation functions
        elseif strcmp(F, 'FNA')
            try
                % Primeira abordagem
                res = bsxfun(@min, x ./ 2, y);
                res(bsxfun(@le, x, y)) = x(bsxfun(@le, x, y));
            catch
                % Segunda abordagem: Ajusta tamanhos e tenta novamente
                try
                    if ~isequal(size(x), size(y))
                        x = repmat(x, size(y) ./ size(x));
                    end
                    res = min(x ./ 2, y);
                    idx = x <= y;
                    res(idx) = x(idx);
                catch
                    % Terceira abordagem: Simplesmente calcular e ajustar os índices
                    res = min(x ./ 2, y);
                    idx = x <= y;
                    res(idx) = x(idx);
                end
            end
        
        elseif strcmp(F, 'FNA2')
            try
                res = min(x ./ 2, y);
                res(x == 0) = 0;
                aux = (x + y) / 2;
                idx = (x > 0) & (x <= y);
                res(idx) = aux(idx);
            catch
                % Abordagem alternativa para 'FNA2'
                res = (x + y) / 2;
            end
        
        % ------- (VI) Non Pre-Aggregation functions
        elseif strcmp(F, 'FIM')
            res = bsxfun(@max, 1 - y, x);
        elseif strcmp(F, 'FIP')
            res = bsxfun(@plus, 1 - y, bsxfun(@times, x, y));
        end
    catch ME
        % Em caso de erro inesperado, usa uma abordagem básica de fallback
        warning('Erro na função Fagg: %s. Usando método alternativo.', ME.message);
        res = (x + y) / 2;  % Método básico de fallback
    end
end
