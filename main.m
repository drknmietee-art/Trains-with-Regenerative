%% MAIN  Deep-Learning-Assisted EMS + PQ Coordination for a Hydrogen FC Hybrid Train
%  Reproduces the results of the manuscript
%  "DL_EMS_PQ_Hydrogen_FC_Train_IEEE_TTE".
%
%  Run this file in MATLAB R2024b.  It: (1) generates the drive cycle,
%  (2) trains the LSTM forecaster and the Q-learning DRL agent, (3) runs the
%  PI / ECMS / DRL energy simulations, (4) runs the active-filter PQ simulation,
%  (5) builds the Simulink + Simscape models (.slx) for the repository,
%  (6) runs Monte-Carlo robustness, and (7) writes figures/tables to results/.
%
%  Toolboxes: base Simulink required. Deep Learning Toolbox used if present
%  (else moving-average fallback). Simscape Electrical used for the switching
%  PQ model if present (else sim_pq_apf.m). No RL Toolbox needed.

clear; clc; close all;
% --- self-locating path setup (works no matter the current folder) ---
thisDir = fileparts(mfilename('fullpath'));
if isempty(thisDir), thisDir = pwd; end
addpath(thisDir); cd(thisDir);
if ~exist('results','dir'), mkdir results; end
% --- dependency check (clear message instead of "Unrecognized function") ---
req = {'fcht_params','gen_drive_cycle','fc_model','ems_ecms','ems_pi', ...
       'sim_energy','train_drl_agent','drl_state_index','drl_policy', ...
       'sim_pq_apf','compute_thd_pf','results_table','run_montecarlo'};
miss = req(cellfun(@(f) isempty(which(f)), req));
if ~isempty(miss)
    error(['Missing project files: %s\nExtract ALL .m files into the SAME folder as main.m.'], strjoin(miss,', '));
end
rng(1);
p  = fcht_params();

%% 1) Drive cycle (Fig. 4)
dc = gen_drive_cycle(p);
fprintf('Drive cycle: %.2f km, peak demand %.0f kW\n', dc.dist/1000, max(dc.Pdem)/1e3);

%% 2) Train LSTM forecaster + DRL agent
fprintf('Training LSTM forecaster...\n');
net = train_lstm_forecaster(dc, p);
fprintf('Training DRL (Q-learning) agent (%d episodes)...\n', p.drl.episodes);
[Q, rewardHist] = train_drl_agent(dc, p, net);

%% 3) Energy-management simulations
Rpi = sim_energy(dc, p, 'pi');
Rec = sim_energy(dc, p, 'ecms', net);
Rdl = sim_energy(dc, p, 'drl',  net, Q);

%% 4) Power-quality (active filter) simulation  (Table IV)
PQ = sim_pq_apf(p);

%% 5) Build Simulink + Simscape models for the repo (optional run of energy slx)
try
    build_energy_model(dc, p, 'drl', Q, net);
    % Uncomment to run the Simulink energy model and cross-check:
    % simOut = sim('FCHT_EMS'); disp('FCHT_EMS.slx ran OK');
catch ME, warning('Energy model build skipped: %s', ME.message); end
try
    build_pq_switching_model(p);
catch ME, warning('Simscape PQ model build skipped: %s', ME.message); end

%% 6) Monte-Carlo robustness (Table V, Fig. 12)
MC = run_montecarlo(p, 200, net, Q);
disp('Monte-Carlo summary:'); disp(MC.summary);

%% 7) Results tables and figures
T = results_table(Rpi, Rec, Rdl, PQ);
disp('Headline results (Tables III & IV):'); disp(T);
writetable(T, fullfile('results','results_tables_III_IV.csv'));
writetable(MC.summary, fullfile('results','table_V_montecarlo.csv'));

% Fig. 4 -- drive cycle
f=figure('Name','Fig4'); 
subplot(2,1,1); plot(dc.t,dc.v*3.6,'LineWidth',1.2); grid on; ylabel('Speed (km/h)'); title('Drive cycle');
subplot(2,1,2); plot(dc.t,dc.Pdem/1e3,'LineWidth',1.2); grid on; ylabel('P_{dem} (kW)'); xlabel('Time (s)');
saveas(f,fullfile('results','Fig4_drivecycle.png'));

% Fig. 6 -- training convergence + forecast
f=figure('Name','Fig6');
subplot(2,1,1); plot(rewardHist,'LineWidth',1.1); grid on; xlabel('Episode'); ylabel('Episodic reward'); title('DRL convergence');
subplot(2,1,2); plot(dc.t,dc.Pdem/1e3,dc.t,Rdl.Pfore/1e3,'--','LineWidth',1.1); grid on;
legend('Actual demand','LSTM forecast'); xlabel('Time (s)'); ylabel('kW');
saveas(f,fullfile('results','Fig6_training.png'));

% Fig. 9 -- power split + states (DRL)
f=figure('Name','Fig9');
subplot(2,1,1); plot(dc.t,[Rdl.Pfc Rdl.Pb Rdl.Psc]/1e3,'LineWidth',1.1); grid on;
legend('P_{fc}','P_{bat}','P_{sc}'); ylabel('Power (kW)'); title('DRL power split');
subplot(2,1,2); yyaxis left; plot(dc.t,Rdl.SOC,'LineWidth',1.2); ylabel('Battery SOC');
yyaxis right; plot(dc.t,Rdl.Vsc,'LineWidth',1.2); ylabel('V_{sc} (V)'); xlabel('Time (s)');
saveas(f,fullfile('results','Fig9_powersplit.png'));

% Fig. 10 -- PQ waveforms + spectrum
f=figure('Name','Fig10');
n=round(4/p.pq.f*p.pq.fs); idx=numel(PQ.t)-n+1:numel(PQ.t);
subplot(2,1,1); plot(PQ.t(idx),PQ.iL(idx),PQ.t(idx),PQ.isrc(idx),'LineWidth',1.1); grid on;
legend('Load current','Source current (after APF)'); ylabel('Current (A)'); title('Auxiliary-bus PQ');
subplot(2,1,2);
Y=abs(fft(PQ.isrc(idx).*(0.5-0.5*cos(2*pi*(0:numel(idx)-1).'/(numel(idx)-1)))))/numel(idx)*2; fax=(0:numel(idx)-1)*p.pq.fs/numel(idx);
kk=fax<=1500; stem(fax(kk),Y(kk),'filled'); grid on; xlabel('Frequency (Hz)'); ylabel('|I| (A)');
saveas(f,fullfile('results','Fig10_pq.png'));

% Fig. 12 -- Monte-Carlo histograms
f=figure('Name','Fig12');
subplot(1,2,1); histogram(MC.H2,20); grid on; xlabel('H_2 (g/km)'); ylabel('Count'); title('H_2 consumption');
subplot(1,2,2); histogram(MC.THD,20); grid on; xlabel('THD (%)'); title('Source-current THD');
saveas(f,fullfile('results','Fig12_montecarlo.png'));

fprintf('\nDone. Figures and tables written to results/.\n');
save(fullfile('results','workspace.mat'),'Rpi','Rec','Rdl','PQ','MC','T','Q','rewardHist');
