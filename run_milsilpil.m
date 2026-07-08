function run_milsilpil()
%RUN_MILSILPIL  Generate genuine Fig. 11 (MIL/SIL/PIL cross-tier verification)
%  and its metrics for the manuscript.
%
%  MIL : sim_energy.m (floating-point reference model)
%  SIL : ems_step_sil.m compiled to C via MATLAB Coder (MEX), same loop
%  PIL : optional -- run the same generated code on an embedded board
%        (see PIL_SETUP.md); export the trace to results/pil_trace.csv
%        (two columns: t, Pfc) and re-run this script to overlay it and
%        to include the measured worst-case execution time from
%        results/pil_wcet_us.txt (a single number, microseconds).
%
%  Prerequisite: run main.m once so results/workspace.mat holds the trained Q.
%
%  Outputs:  results/Fig11_milsilpil.png
%            results/fig11_metrics.csv  (deviation %, per-step timing)

p  = fcht_params();
assert(exist(fullfile('results','workspace.mat'),'file')==2, ...
    'Run main.m first: results/workspace.mat (trained Q) not found.');
S  = load(fullfile('results','workspace.mat'),'Q');  Q = S.Q;
dc = gen_drive_cycle(p);                 % same cycle as main.m
N  = numel(dc.t);

% ---------------- MIL (reference model) ----------------
Rmil  = sim_energy(dc, p, 'drl', [], Q);
Pfore = Rmil.Pfore;                      % identical forecast for all tiers

% ---------------- parameter vector for the codegen step ----------------
c = [p.sim.Ts_ems; p.fc.Pmax; p.fc.Vnom; p.fc.dIdt_max; p.fc.eta_max; ...
     p.h2.LHV; p.bat.E; p.bat.Pmax; p.bat.SOCmin; p.bat.SOCmax; ...
     p.bat.SOCref; p.sc.C; p.sc.Vmin; p.sc.Vmax; p.sc.Pmax; ...
     p.ecms.fc_lp; p.ecms.s; p.ecms.kSOC; ...
     p.drl.nSOC; p.drl.nPdem; p.drl.nAct];

% ---------------- SIL: compile ems_step_sil to C (MEX) ----------------
haveCoder = license('test','MATLAB_Coder') && ~isempty(which('codegen'));
if haveCoder
    fprintf('Generating C code (MATLAB Coder) for ems_step_sil...\n');
    codegen('ems_step_sil','-args', ...
        {zeros(8,1), int32(3), coder.typeof(Q), zeros(21,1)}, ...
        '-o','ems_step_sil_mex');
    stepFcn = @(u) ems_step_sil_mex(u, int32(3), Q, c);
    silLabel = 'SIL (generated C, MATLAB Coder)';
else
    warning(['MATLAB Coder not found: running ems_step_sil interpreted. ', ...
        'This checks algorithmic equivalence only -- a true SIL claim ', ...
        'requires the compiled C version.']);
    stepFcn = @(u) ems_step_sil(u, int32(3), Q, c);
    silLabel = 'SIL step (interpreted fallback)';
end

% ---------------- closed-loop SIL run + per-step timing ----------------
SOC = p.bat.SOC0; Vsc = p.sc.V0; Ifc_prev = 0; Pb_lp = 0; piS = [0;0];
Pfc_sil = zeros(N,1); tstep = zeros(N,1);
for k = 1:N
    u = [dc.Pdem(k); Pfore(k); SOC; Vsc; Ifc_prev; Pb_lp; piS(1); piS(2)];
    t0 = tic;  y = stepFcn(u);  tstep(k) = toc(t0);
    SOC = y(1); Vsc = y(2); Ifc_prev = y(3); Pb_lp = y(4);
    Pfc_sil(k) = y(5); piS = y(9:10);
end
devSIL = 100*max(abs(Pfc_sil - Rmil.Pfc))/max(abs(Rmil.Pfc));
tmean  = 1e6*mean(tstep);  tmax = 1e6*max(tstep);

% ---------------- PIL: overlay measured trace if provided ----------------
pilFile = fullfile('results','pil_trace.csv');
havePIL = exist(pilFile,'file')==2;
if havePIL
    T = readmatrix(pilFile);
    Pfc_pil = interp1(T(:,1), T(:,2), dc.t, 'previous', 'extrap');
    devPIL  = 100*max(abs(Pfc_pil - Rmil.Pfc))/max(abs(Rmil.Pfc));
end
wcetFile = fullfile('results','pil_wcet_us.txt');
wcet = NaN;
if exist(wcetFile,'file')==2, wcet = str2double(strtrim(fileread(wcetFile))); end

% ---------------- Fig. 11 ----------------
f = figure('Position',[80 80 900 620],'Color','w');
subplot(2,1,1); hold on; grid on;
plot(dc.t, Rmil.Pfc/1e3, 'LineWidth', 1.6);
plot(dc.t, Pfc_sil/1e3, '--', 'LineWidth', 1.1);
lg = {'MIL (reference model)', silLabel};
if havePIL, plot(dc.t, Pfc_pil/1e3, ':', 'LineWidth', 1.1); lg{end+1}='PIL (embedded target)'; end
legend(lg,'Location','best'); xlabel('Time (s)'); ylabel('P_{fc} ref (kW)');
title('Supervisory-loop FC power reference across verification tiers');

subplot(2,1,2); grid on;
semilogy(dc.t, max(abs(Pfc_sil - Rmil.Pfc),1e-9)/1e3, 'LineWidth', 1.0); hold on;
if havePIL, semilogy(dc.t, max(abs(Pfc_pil - Rmil.Pfc),1e-9)/1e3, ':','LineWidth',1.0); end
xlabel('Time (s)'); ylabel('|P_{fc} deviation| (kW)');
title(sprintf('Cross-tier deviation: SIL vs MIL max %.3g%% of peak', devSIL));
saveas(f, fullfile('results','Fig11_milsilpil.png'));

% ---------------- metrics ----------------
M = {'SIL max deviation (% of peak Pfc)', devSIL; ...
     'Host per-step mean (us)',           tmean; ...
     'Host per-step max (us)',            tmax};
if havePIL, M(end+1,:) = {'PIL max deviation (% of peak Pfc)', devPIL}; end
if ~isnan(wcet), M(end+1,:) = {'PIL worst-case execution time (us)', wcet}; end
writetable(cell2table(M,'VariableNames',{'Metric','Value'}), ...
    fullfile('results','fig11_metrics.csv'));

fprintf('\n==== Fig. 11 metrics ====\n');
fprintf('SIL vs MIL max deviation : %.4g %% of peak Pfc\n', devSIL);
fprintf('Host per-step time       : mean %.1f us, max %.1f us (control step 100 us budget note: host timing is indicative only; the PIL WCET is the citable number)\n', tmean, tmax);
if havePIL, fprintf('PIL vs MIL max deviation : %.4g %%\n', devPIL); end
if ~isnan(wcet), fprintf('PIL measured WCET        : %.1f us\n', wcet); end
if ~havePIL
    fprintf('\nPIL not yet run. See PIL_SETUP.md, then save results/pil_trace.csv\n');
    fprintf('and results/pil_wcet_us.txt and re-run this script.\n');
end
end
