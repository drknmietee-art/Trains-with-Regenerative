function idx = drl_state_index(Pdem, SOC, Pfore, p)
%DRL_STATE_INDEX  Map continuous (SOC, demand, forecast-sign) to a Q-table row.
sBin = min(max(round((SOC - p.bat.SOCmin)/(p.bat.SOCmax-p.bat.SOCmin) ...
                     *(p.drl.nSOC-1)),0),p.drl.nSOC-1);
Pn   = min(max(Pdem/p.fc.Pmax,0),1);           % normalise by FC rating
dBin = min(max(round(Pn*(p.drl.nPdem-1)),0),p.drl.nPdem-1);
fBit = double(Pfore < 0);                       % 1 if regen expected
idx  = sBin*p.drl.nPdem + dBin + 1 + fBit*(p.drl.nSOC*p.drl.nPdem);
end
