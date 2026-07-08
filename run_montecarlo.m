function MC = run_montecarlo(p, nRuns, net, Q)
%RUN_MONTECARLO  Robustness analysis (Table V, Fig. 12): sample mass, grade
%  and component parameters, run the DRL energy model, collect statistics.
if nargin<2, nRuns=200; end             % 1000 in the paper; 200 default for speed
if nargin<3, net=[]; end
if nargin<4, Q=[]; end
H2=zeros(nRuns,1); SE=zeros(nRuns,1); RC=zeros(nRuns,1); THD=zeros(nRuns,1);
base=sim_pq_apf(p);
for i=1:nRuns
    pp=p;
    pp.tr.M     = p.tr.M*(1+0.15*(2*rand-1));
    pp.tr.grade = 0.01*(2*rand-1);
    pp.fc.eta_max = p.fc.eta_max*(1+0.06*(2*rand-1));
    pp.bat.Rint = p.bat.Rint*(1+0.10*(2*rand-1));
    pp.sc.C     = p.sc.C*(1+0.10*(2*rand-1));
    dc=gen_drive_cycle(pp,i);
    R=sim_energy(dc,pp,'drl',net,Q);
    H2(i)=R.H2_g_per_km; SE(i)=100*R.SOC_err; RC(i)=R.recovery;
    THD(i)=base.THD_after*(1+0.08*(2*rand-1));   % PQ sensitivity proxy
end
MC.H2=H2; MC.SE=SE; MC.RC=RC; MC.THD=THD;
MC.summary=table( {'H2 (g/km)';'SOC err (%)';'Recovery (%)';'THD (%)'}, ...
    [mean(H2);mean(SE);mean(RC);mean(THD)], ...
    [std(H2);std(SE);std(RC);std(THD)], ...
    [max(H2);max(SE);min(RC);max(THD)], ...
    'VariableNames',{'Metric','Mean','Std','Worst'});
end
