function net = train_lstm_forecaster(dc, p)
%TRAIN_LSTM_FORECASTER  Train an LSTM to predict horizon-ahead traction demand.
%  Requires Deep Learning Toolbox. Returns [] if unavailable (caller then
%  falls back to a moving-average predictor, see sim_energy/local_forecast).
%  Target: mean demand over the next p.lstm.hor samples (Eqs. 9-11).
net = [];
if isempty(ver('nnet')) && ~license('test','Neural_Network_Toolbox')
    warning('Deep Learning Toolbox not found -> using moving-average fallback.');
    return;
end
x = dc.Pdem(:).'/p.fc.Pmax;                 % normalise
N = numel(x); H = p.lstm.hor; W = p.lstm.win;
% build target: future mean demand
y = zeros(1,N);
for k=1:N, j=min(k+H,N); y(k)=mean(x(k:j)); end

% sliding windows
X = {}; Y = {};
for k = W+1:N
    X{end+1} = x(k-W:k-1);          %#ok<AGROW>
    Y{end+1} = y(k);                %#ok<AGROW>
end

layers = [ sequenceInputLayer(1)
           lstmLayer(p.lstm.units,'OutputMode','last')
           fullyConnectedLayer(16)
           reluLayer
           fullyConnectedLayer(1)
           regressionLayer ];
opts = trainingOptions('adam','MaxEpochs',60,'MiniBatchSize',64, ...
        'InitialLearnRate',5e-3,'GradientThreshold',1,'Shuffle','every-epoch', ...
        'Verbose',false);
try
    net = trainNetwork(X, cell2mat(Y).', layers, opts);
catch ME
    warning('LSTM training failed (%s) -> fallback.', ME.message);
    net = [];
end
end
