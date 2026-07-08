function [Q, hist] = train_drl_agent(dc, p, net)
%TRAIN_DRL_AGENT  Tabular Q-learning power-split agent, warm-started by ECMS.
%  Self-contained (NO Reinforcement Learning Toolbox required).
%  State  : discretised (SOC, demand, regen-forecast)  -> drl_state_index
%  Action : FC power level in {0..Pmax} (nAct levels)
%  Reward : Eq. (12) of the paper (H2, charge-sustain, FC slew, THD).
if nargin<3, net=[]; end
nS = 2*p.drl.nSOC*p.drl.nPdem;  nA = p.drl.nAct;
Q  = zeros(nS,nA);

% ---- warm start: bias Q toward the ECMS action in each state ----
for sBin=0:p.drl.nSOC-1
  SOC = p.bat.SOCmin + sBin/(p.drl.nSOC-1)*(p.bat.SOCmax-p.bat.SOCmin);
  for dBin=0:p.drl.nPdem-1
    Pdem = dBin/(p.drl.nPdem-1)*p.fc.Pmax;
    Pfc_e = ems_ecms(Pdem, SOC, p);
    aE = round(Pfc_e/p.fc.Pmax*(nA-1))+1;
    for fBit=0:1
      s = sBin*p.drl.nPdem + dBin + 1 + fBit*(p.drl.nSOC*p.drl.nPdem);
      Q(s,aE) = 0.5;                      % small optimistic bias
    end
  end
end

Ts=p.sim.Ts_ems; N=numel(dc.t);
Pfore = local_fore(dc.Pdem,p,net);
w = p.drl.w;  hist = zeros(p.drl.episodes,1);

for ep=1:p.drl.episodes
  eps = p.drl.eps0*(1 - ep/p.drl.episodes);
  SOC=p.bat.SOC0; Vsc=p.sc.V0; Ifc_prev=0; Pb_lp=0; Rtot=0;
  s = drl_state_index(dc.Pdem(1),SOC,Pfore(1),p);
  for k=1:N-1
    if rand<eps, a=randi(nA); else, [~,a]=max(Q(s,:)); end
    Pfc=(a-1)/(nA-1)*p.fc.Pmax;
    % environment step (same physics as sim_energy)
    [Ifc,~]=fc_model(Pfc,p);
    dI=min(max(Ifc-Ifc_prev,-p.fc.dIdt_max*Ts),p.fc.dIdt_max*Ts);
    Ifc=Ifc_prev+dI; Pfc=min(max(Ifc*p.fc.Vnom,0),p.fc.Pmax);
    [~,mdot]=fc_model(Pfc,p);
    Preq=dc.Pdem(k)-Pfc;
    aLP=Ts/(Ts+1/(2*pi*p.ecms.fc_lp)); Pb_lp=Pb_lp+aLP*(Preq-Pb_lp);
    Pb=min(max(Pb_lp,-p.bat.Pmax),p.bat.Pmax); Psc=Preq-Pb;
    SOC=min(max(SOC-Pb*Ts/p.bat.E,p.bat.SOCmin),p.bat.SOCmax);
    Esc=min(max(0.5*p.sc.C*Vsc^2-Psc*Ts,0.5*p.sc.C*p.sc.Vmin^2),0.5*p.sc.C*p.sc.Vmax^2);
    Vsc=sqrt(2*Esc/p.sc.C);
    THDp=0.02+0.001*abs(Psc)/1e3;
    r = -( w(1)*mdot/1e-3 + w(2)*(SOC-p.bat.SOCref)^2 + ...
           w(3)*abs(dI)/Ts/p.fc.dIdt_max + w(4)*THDp );
    sN = drl_state_index(dc.Pdem(k+1),SOC,Pfore(k+1),p);
    Q(s,a) = Q(s,a) + p.drl.alpha*( r + p.drl.gamma*max(Q(sN,:)) - Q(s,a) );
    s=sN; Ifc_prev=Ifc; Rtot=Rtot+r;
  end
  hist(ep)=Rtot;
end
end

function Pf=local_fore(Pdem,p,net)
N=numel(Pdem); Pf=zeros(N,1); H=p.lstm.hor;
if ~isempty(net)
  try, Pf=lstm_predict(net,Pdem,p); return; catch, end
end
for k=1:N, j=min(k+H,N); Pf(k)=mean(Pdem(k:j)); end
end
