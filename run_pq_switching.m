function PQ = run_pq_switching(p)
%RUN_PQ_SWITCHING  Build & simulate the Simscape Electrical PQ model, then
%  evaluate THD/PF from the logged currents.  Falls back to sim_pq_apf if the
%  Simscape model cannot be simulated on this installation.
if nargin<1, p=fcht_params(); end
global PQ_CTX; PQ_CTX=[];
try
    mdl=build_pq_switching_model(p);
    assignin('base','p',p);
    simOut=sim(mdl,'StopTime','0.24');
    is=evalin('base','is_pq'); f0=p.pq.f; fs=1/p.sim.Ts_pq;
    n=round(8/f0*fs); y=is.signals.values(:); idx=numel(y)-n+1:numel(y);
    [THDa,PFa]=compute_thd_pf(y(idx),fs,f0);
    fprintf('Simscape PQ: source THD = %.2f%%, PF = %.3f\n',THDa,PFa);
    PQ.THD_after=THDa; PQ.PF_after=PFa; PQ.sim=simOut;
catch ME
    warning('Simscape PQ run failed (%s). Using sim_pq_apf.m instead.',ME.message);
    PQ=sim_pq_apf(p);
end
end
