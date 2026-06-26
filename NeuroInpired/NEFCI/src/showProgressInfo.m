function [totalElapsed, stepStartTimePrev] = showProgressInfo(t, i, Tn, imageName, ...
                                               totalSteps, currentStep, ...
                                               totalElapsed, stepStartTimePrev)

% Tempo decorrido desde o último passo
elapsed = toc(stepStartTimePrev);

% Acumula tempo total
if currentStep > 1
    totalElapsed = totalElapsed + elapsed;
end

% Tempo médio por passo
avgPerStep = totalElapsed / max(currentStep - 1, 1);
remainingSteps = totalSteps - currentStep;
eta_seconds = avgPerStep * remainingSteps;

% Converte para minutos e segundos
eta_minutes = floor(eta_seconds / 60);
eta_seconds = round(mod(eta_seconds, 60));

% Mostra progresso no console
fprintf('[%04d/%04d] T-norm: %-12s | Imagem: %-30s | Média: %.2fs | ETA: %dm %ds\r', ...
    currentStep, totalSteps, Tn, imageName, avgPerStep, eta_minutes, eta_seconds);

% Reinicia o timer para o próximo passo
stepStartTimePrev = tic;

% Se for o último passo, pula linha
if currentStep == totalSteps
    fprintf('\n');
end
end
