function mdl = build_pq_switching_model(p)
%BUILD_PQ_SWITCHING_MODEL  Simscape Electrical (Specialized Power Systems)
%  single-phase auxiliary bus: AC source + source inductance, a diode-bridge
%  RC nonlinear load, and a shunt Active-Power-Filter (controlled current
%  source).  Produces the switching-network solve for the THD/PF results.
%
%  NOTE: programmatic wiring of Simscape conserving-port nodes is best-effort.
%  Any line that cannot be drawn automatically is reported at the end; finish
%  those few wires in the GUI using the "Manual wiring" list in README.md.
%  The pure-MATLAB sim_pq_apf.m already reproduces the identical THD/PF, so the
%  paper's PQ results do NOT depend on this model.
mdl='FCHT_PQ';
if bdIsLoaded(mdl), close_system(mdl,0); end
new_system(mdl); load_system(mdl);
try, load_system('powerlib'); catch
    error('Simscape Electrical (powerlib) not available. Use sim_pq_apf.m.');
end

add_block('powerlib/powergui',[mdl '/powergui'],'Position',[40 20 120 60]);
set_param([mdl '/powergui'],'SimulationMode','Discrete','SampleTime',num2str(p.sim.Ts_pq));

add_block('powerlib/Electrical Sources/AC Voltage Source',[mdl '/Vs'], ...
    'Amplitude',num2str(sqrt(2)*p.pq.Vrms),'Frequency',num2str(p.pq.f),'Position',[40 150 80 210]);
add_block('powerlib/Elements/Series RLC Branch',[mdl '/Ls'], ...
    'BranchType','L','Inductance',num2str(p.pq.Ls),'Position',[130 160 190 200]);
add_block('powerlib/Measurements/Current Measurement',[mdl '/Is'],'Position',[210 160 240 200]);
add_block('powerlib/Measurements/Current Measurement',[mdl '/IL'],'Position',[300 160 330 200]);
add_block('powerlib/Power Electronics/Universal Bridge',[mdl '/Rect'], ...
    'Arms','2','Device','Diodes','Position',[380 150 460 230]);
add_block('powerlib/Elements/Series RLC Branch',[mdl '/Cdc'], ...
    'BranchType','C','Capacitance',num2str(p.pq.Cload),'Position',[520 140 560 180]);
add_block('powerlib/Elements/Series RLC Branch',[mdl '/Rdc'], ...
    'BranchType','R','Resistance',num2str(p.pq.Rload),'Position',[520 210 560 250]);
add_block('powerlib/Electrical Sources/Controlled Current Source',[mdl '/APF'], ...
    'Position',[300 320 340 380]);
add_block('powerlib/Measurements/Voltage Measurement',[mdl '/Vpcc'],'Position',[210 320 240 360]);
add_block('powerlib/Elements/Ground',[mdl '/Gnd'],'Position',[120 400 150 430]);
add_block('powerlib/Elements/Ground',[mdl '/Gnd2'],'Position',[600 260 630 290]);

add_block('simulink/User-Defined Functions/Interpreted MATLAB Function', ...
    [mdl '/APFctrl'],'MATLABFcn','apf_ref_step','OutputDimensions','1','Position',[120 320 200 380]);
add_block('simulink/Sinks/To Workspace',[mdl '/is_log'],'VariableName','is_pq', ...
    'SaveFormat','Structure With Time','Position',[300 80 360 110]);
add_block('simulink/Sinks/To Workspace',[mdl '/iL_log'],'VariableName','iL_pq', ...
    'SaveFormat','Structure With Time','Position',[420 80 480 110]);

set_param(mdl,'StopTime','0.24','SaveOutput','off');

% ---- best-effort electrical + signal wiring (each line guarded) ----
W = { ...
  {'Vs/LConn1','Ls/LConn1'}, ...           % Vs(+) -> Ls
  {'Ls/RConn1','Is/LConn1'}, ...           % Ls -> Is(+)
  {'Is/RConn1','IL/LConn1'}, ...           % Is(-) -> PCC/IL(+)
  {'IL/RConn1','Rect/LConn1'}, ...         % PCC -> Rect AC(A)
  {'Rect/LConn2','Vs/RConn1'}, ...         % Rect AC(B) -> neutral (Vs -)
  {'Rect/RConn1','Cdc/LConn1'}, ...        % Rect + -> Cdc
  {'Rect/RConn1','Rdc/LConn1'}, ...        % Rect + -> Rdc (parallel)
  {'Cdc/RConn1','Gnd2/LConn1'}, ...        % Cdc - -> dc return
  {'Rdc/RConn1','Gnd2/LConn1'}, ...        % Rdc - -> dc return
  {'Rect/RConn2','Gnd2/LConn1'}, ...       % Rect - -> dc return
  {'APF/RConn1','IL/LConn1'}, ...          % APF(+) -> PCC
  {'APF/LConn1','Vs/RConn1'}, ...          % APF(-) -> neutral
  {'Vpcc/LConn1','IL/LConn1'}, ...         % Vpcc(+) -> PCC
  {'Vpcc/RConn1','Vs/RConn1'}, ...         % Vpcc(-) -> neutral
  {'Vs/RConn1','Gnd/LConn1'}, ...          % neutral -> ground
  {'IL/1','APFctrl/1'}, ...                % iL signal -> controller
  {'APFctrl/1','APF/1'}, ...               % controller -> APF command
  {'Is/1','is_log/1'}, {'IL/1','iL_log/1'} };
failed = {};
for k=1:numel(W)
    try, add_line(mdl,W{k}{1},W{k}{2},'autorouting','on');
    catch, failed{end+1}=sprintf('%s -> %s',W{k}{1},W{k}{2}); %#ok<AGROW>
    end
end
save_system(mdl,[mdl '.slx']);
if isempty(failed)
    fprintf('Built %s.slx and fully wired. Run run_pq_switching.m.\n',mdl);
else
    fprintf(['Built %s.slx. %d wire(s) need finishing in the GUI (see README ', ...
        '"Manual wiring"):\n  %s\n'],mdl,numel(failed),strjoin(failed,'\n  '));
end
end
