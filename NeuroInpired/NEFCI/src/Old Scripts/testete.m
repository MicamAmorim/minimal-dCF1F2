%%
teste = imread('D:\Desktop\EdgeDetection_Agg\Ensemble-Agg-ED\dataset\images\train\8049.jpg');

Experiment.mshift.spatialSupport=5;
Experiment.mshift.tonalSupport=25;
Experiment.mshift.stopCondition=0.05; %0.05

teste2 = imSmoother(teste,'mshift',Experiment.mshift.spatialSupport,Experiment.mshift.tonalSupport,Experiment.mshift.stopCondition);
imshow(uint8(teste2))
%%
teste = imread('D:\Desktop\EdgeDetection_Agg\Ensemble-Agg-ED\dataset\images\train\8049.jpg');
if max(teste(:))>1.01
    teste = double(teste)./255.0;
end

Experiment.grav.iterations = 6;%30, 50 <- intensidade
Experiment.grav.minDistInfFactor = 0.1;%0.05, 0.02, -> 0.1
Experiment.grav.gConst = 0.05;%0.05
Experiment.grav.colorFactor = 70;%20, 70
Experiment.grav.colorMetric = 'euc';
Experiment.grav.posMetric = 'euc';

[teste2, ~] = gravitationalSmoothing(teste, Experiment.grav.iterations, Experiment.grav);
imshow(teste2);