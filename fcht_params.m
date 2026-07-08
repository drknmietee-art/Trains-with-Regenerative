function p = fcht_params()
%FCHT_PARAMS  Parameters for the Hydrogen Fuel-Cell Hybrid Train (Table II).
%  Returns a struct P used by every script in the project.
%  Units are SI unless noted.  Values match the manuscript
%  "DL_EMS_PQ_Hydrogen_FC_Train_IEEE_TTE".

% ---- Fuel-cell stack (PEM) ----
p.fc.Pmax    = 250e3;     % W   rated stack power
p.fc.Ncell   = 400;       % -   number of cells
p.fc.Eoc     = 400;       % V   open-circuit stack voltage (approx)
p.fc.Rint    = 0.055;     % ohm lumped internal resistance (stack)
p.fc.Vnom    = 380;       % V   nominal stack voltage at rated power
p.fc.dIdt_max= 150;       % A/s max stack current slew (durability limit)
p.fc.eta_max = 0.55;    % -   peak LHV efficiency (part-load)

% ---- Hydrogen ----
p.h2.M       = 2.016e-3;  % kg/mol  H2 molar mass
p.h2.F       = 96485;     % C/mol   Faraday constant
p.h2.LHV     = 120e6;     % J/kg    lower heating value

% ---- Battery (Li-ion) ----
p.bat.E      = 60e3*3600; % J   usable energy (60 kWh)
p.bat.Vnom   = 650;       % V
p.bat.Rint   = 0.08;      % ohm
p.bat.Pmax   = 300e3;     % W   discharge/charge power limit
p.bat.SOC0   = 0.65;      % -   initial SOC
p.bat.SOCref = 0.65;      % -   charge-sustaining reference
p.bat.SOCmin = 0.30;
p.bat.SOCmax = 0.90;

% ---- Supercapacitor ----
p.sc.C       = 32;        % F
p.sc.Vmax    = 650;       % V
p.sc.Vmin    = 325;       % V (50% voltage -> 75% energy usable)
p.sc.V0      = 600;       % V initial
p.sc.Rint    = 0.01;      % ohm
p.sc.Pmax    = 250e3;     % W

% ---- DC bus / converters ----
p.dc.Vbus    = 750;       % V
p.dc.Cbus    = 20e-3;     % F
p.dc.fsw     = 20e3;      % Hz SiC DC-DC switching frequency
p.dc.eta_cnv = 0.98;      % converter efficiency

% ---- Train longitudinal dynamics ----
p.tr.M       = 52e3;      % kg laden mass
p.tr.delta   = 1.08;      % rotating-mass factor
p.tr.g       = 9.81;      % m/s^2
p.tr.grade   = 0.0;       % rad (level track by default)
p.tr.eta_dt  = 0.90;      % driveline efficiency (motoring)
% Davis running resistance  F_res = A + B*v + C*v^2  (SI, v in m/s)
p.tr.A       = 3100;      % N
p.tr.B       = 44;        % N/(m/s)
p.tr.C       = 6.6;       % N/(m/s)^2
p.tr.Paux    = 25e3;      % W  average auxiliary (hotel) load

% ---- Simulation timing ----
p.sim.Ts_ems = 0.1;       % s   EMS / energy-model step
p.sim.Ts_pq  = 5e-6;      % s   power-quality (switching) step
p.sim.Tend   = 180;       % s   drive-cycle duration

% ---- LSTM forecaster ----
p.lstm.win   = 200;       % samples (20 s at Ts_ems)
p.lstm.hor   = 50;        % samples (5 s ahead)
p.lstm.units = 48;

% ---- DRL (Q-learning) agent ----
p.drl.gamma  = 0.98;
p.drl.alpha  = 1e-3;      % learning rate
p.drl.eps0   = 0.30;      % initial epsilon (exploration)
p.drl.episodes = 400;
p.drl.nSOC   = 21;        % SOC bins
p.drl.nPdem  = 21;        % demand bins
p.drl.nAct   = 11;        % FC power levels (actions)
% reward weights: [H2, charge-sustain, FC slew, THD]
p.drl.w      = [1.0, 8.0, 0.02, 0.5];

% ---- ECMS ----
p.ecms.s     = 2.0;       % base equivalence factor
p.ecms.kSOC  = 6.0;       % SOC-adaptive gain on s (charge sustaining)
p.ecms.fc_lp = 0.5;       % Hz  low-pass corner splitting FC/battery vs SC

% ---- Power-quality / auxiliary bus (single phase) ----
p.pq.Vrms    = 400;       % V   auxiliary bus RMS
p.pq.f       = 50;        % Hz
p.pq.Ls      = 0.5e-3;    % H   source inductance
p.pq.Rload   = 12;        % ohm rectifier dc load
p.pq.Cload   = 470e-6;    % F   rectifier dc capacitor
p.pq.Lf      = 2e-3;      % H   APF coupling inductance
p.pq.hyst    = 0.5;       % A   hysteresis band
p.pq.fs      = 200e3;     % Hz  PQ solver sample rate for MATLAB APF sim
end
