function mdl = build_energy_model(dc, p, mode, Q, net)
%BUILD_ENERGY_MODEL  Programmatically build the base-Simulink energy model
%  FCHT_EMS.slx of the FC/battery/SC powertrain + deep-learning EMS.
%  Discrete model; the EMS+plant physics live in an Interpreted MATLAB Function
%  block (ems_plant_step) with unit-delay state feedback.  Runs on base
%  Simulink (no add-on toolboxes required).
if nargin<4, Q=[]; end
if nargin<5, net=[]; end
mdl='FCHT_EMS';
if bdIsLoaded(mdl), close_system(mdl,0); end
new_system(mdl); load_system(mdl);

% context for the Interpreted MATLAB Function block
global EMS_CTX; EMS_CTX=struct('p',p,'mode',mode,'Q',Q);

% forecast signal
Pfore = local_fore(dc.Pdem,p,net);
assignin('base','Pdem_sig',[dc.t dc.Pdem]);
assignin('base','Pfore_sig',[dc.t Pfore]);

add_block('simulink/Sources/From Workspace',[mdl '/Pdem'], ...
    'VariableName','Pdem_sig','Position',[30 40 120 80]);
add_block('simulink/Sources/From Workspace',[mdl '/Pfore'], ...
    'VariableName','Pfore_sig','Position',[30 110 120 150]);

% state unit delays (SOC,Vsc,Ifc,Pb_lp)
ic={num2str(p.bat.SOC0),num2str(p.sc.V0),'0','0'};
nm={'UD_SOC','UD_Vsc','UD_Ifc','UD_Plp'};
for i=1:4
    add_block('simulink/Discrete/Unit Delay',[mdl '/' nm{i}], ...
        'InitialCondition',ic{i},'SampleTime',num2str(p.sim.Ts_ems), ...
        'Position',[520 30+70*i 580 60+70*i]);
end

% mux (6) -> Interpreted MATLAB Function -> demux (8)
add_block('simulink/Signal Routing/Mux',[mdl '/Mux'],'Inputs','6', ...
    'Position',[200 40 210 360]);
add_block('simulink/User-Defined Functions/Interpreted MATLAB Function', ...
    [mdl '/EMS'],'MATLABFcn','ems_plant_step','OutputDimensions','8', ...
    'Position',[280 170 400 230]);
add_block('simulink/Signal Routing/Demux',[mdl '/Demux'],'Outputs','8', ...
    'Position',[440 150 450 250]);

% logging
logs={'SOC','Vsc','Ifc','Pblp','Pfc','Pb','Psc','mdot'};
for i=1:8
    add_block('simulink/Sinks/To Workspace',[mdl '/' logs{i}], ...
        'VariableName',logs{i},'SaveFormat','Array', ...
        'SampleTime',num2str(p.sim.Ts_ems),'Position',[620 120+40*i 700 150+40*i]);
end

% ---- wiring ----
add_line(mdl,'Pdem/1','Mux/1','autorouting','on');
add_line(mdl,'Pfore/1','Mux/2','autorouting','on');
for i=1:4, add_line(mdl,[nm{i} '/1'],['Mux/' num2str(i+2)],'autorouting','on'); end
add_line(mdl,'Mux/1','EMS/1','autorouting','on');
add_line(mdl,'EMS/1','Demux/1','autorouting','on');
% feedback: demux outputs 1..4 -> unit delays
for i=1:4, add_line(mdl,['Demux/' num2str(i)],[nm{i} '/1'],'autorouting','on'); end
% all demux outputs -> logging
for i=1:8, add_line(mdl,['Demux/' num2str(i)],[logs{i} '/1'],'autorouting','on'); end

% solver config: fixed-step discrete
set_param(mdl,'SolverType','Fixed-step','Solver','FixedStepDiscrete', ...
    'FixedStep',num2str(p.sim.Ts_ems),'StopTime',num2str(p.sim.Tend), ...
    'SaveOutput','off');
save_system(mdl,[mdl '.slx']);
fprintf('Built %s.slx (mode=%s)\n',mdl,mode);
end

function Pf=local_fore(Pdem,p,net)
N=numel(Pdem); Pf=zeros(N,1); H=p.lstm.hor;
if ~isempty(net), try, Pf=lstm_predict(net,Pdem,p); return; catch, end; end
for k=1:N, j=min(k+H,N); Pf(k)=mean(Pdem(k:j)); end
end
