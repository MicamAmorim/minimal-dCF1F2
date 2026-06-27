function tf = contains(str, pattern)
%CONTAINS Compatibilidade simples MATLAB -> Octave.
% Suporta char/string simples e cell array de strings.

    if iscell(str)
        tf = cellfun(@(s) ~isempty(strfind(s, pattern)), str);
    else
        tf = ~isempty(strfind(str, pattern));
    end
end
