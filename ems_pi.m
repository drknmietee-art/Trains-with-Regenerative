function [Pfc, st] = ems_pi(Pdem, SOC, st, p)
%EMS_PI  Rule-based PI baseline: FC tracks demand + SOC regulation (FC off on regen).
if ~isfield(st,'Pfc'), st.Pfc = 0; st.i = 0; end
Kp = 0.5; Ki = 0.04;
e  = (p.bat.SOCref - SOC);
st.i = st.i + e*p.sim.Ts_ems;
if Pdem > 0, Pref = max(Pdem,0) + (Kp*e + Ki*st.i)*p.fc.Pmax; else, Pref = 0; end
tau = 2.5;
st.Pfc = st.Pfc + (Pref - st.Pfc)*p.sim.Ts_ems/tau;
Pfc = min(max(st.Pfc,0), p.fc.Pmax);
end
