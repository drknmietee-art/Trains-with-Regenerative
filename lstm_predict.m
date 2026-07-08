function Pf = lstm_predict(net, Pdem, p)
%LSTM_PREDICT  Roll the trained LSTM over the demand series -> forecast (W).
x = Pdem(:).'/p.fc.Pmax; N=numel(x); W=p.lstm.win; Pf=zeros(N,1);
for k=1:N
    if k<=W, seg=[repmat(x(1),1,W-k+1), x(1:k-1)]; else, seg=x(k-W:k-1); end
    yp = predict(net, seg, 'MiniBatchSize',1);
    Pf(k) = yp*p.fc.Pmax;
end
end
