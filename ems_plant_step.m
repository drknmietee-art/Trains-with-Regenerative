function y = ems_plant_step(u)
%EMS_PLANT_STEP  One discrete step of the FC/battery/SC powertrain + EMS.
%  Called by the Interpreted MATLAB Function block in FCHT_EMS.slx.
%  Reads mode/params/Q from the global EMS_CTX set by build_energy_model / main.
%  u = [Pdem; Pfore; SOC; Vsc; Ifc_prev; Pb_lp]
%  y = [SOC_n; Vsc_n; Ifc; Pb_lp_n; Pfc; Pb; Psc; mdot]
global EMS_CTX
persistent stPI; if isempty(stPI), stPI=struct(); end
p=EMS_CTX.p; mode=EMS_CTX.mode; Q=EMS_CTX.Q; Ts=p.sim.Ts_ems;
Pdem=u(1); Pfore=u(2); SOC=u(3); Vsc=u(4); Ifc_prev=u(5); Pb_lp=u(6);

switch mode
    case 'pi'
        [Pfc,stPI]=ems_pi(Pdem,SOC,stPI,p);
    case 'ecms'
        Pfc=ems_ecms(Pdem,SOC,p);
    case 'drl'
        s=drl_state_index(Pdem,SOC,Pfore,p);
        a=drl_policy(s,Q,p);
        Pfc=(a-1)/(p.drl.nAct-1)*p.fc.Pmax;
        if Pfore<0, Pfc=0.5*Pfc; end
    otherwise, Pfc=0;
end
Pfc=min(max(Pfc,0),p.fc.Pmax);

[Ifc,~]=fc_model(Pfc,p);
dI=min(max(Ifc-Ifc_prev,-p.fc.dIdt_max*Ts),p.fc.dIdt_max*Ts);
Ifc=Ifc_prev+dI; Pfc=min(max(Ifc*p.fc.Vnom,0),p.fc.Pmax);
[~,mdot]=fc_model(Pfc,p);

Preq=Pdem-Pfc;
aLP=Ts/(Ts+1/(2*pi*p.ecms.fc_lp)); Pb_lp_n=Pb_lp+aLP*(Preq-Pb_lp);
Pb=min(max(Pb_lp_n,-p.bat.Pmax),p.bat.Pmax); Psc=Preq-Pb;
Psc=min(max(Psc,-p.sc.Pmax),p.sc.Pmax);

SOC_n=min(max(SOC-Pb*Ts/p.bat.E,p.bat.SOCmin),p.bat.SOCmax);
Esc=min(max(0.5*p.sc.C*Vsc^2-Psc*Ts,0.5*p.sc.C*p.sc.Vmin^2),0.5*p.sc.C*p.sc.Vmax^2);
Vsc_n=sqrt(2*Esc/p.sc.C);

y=[SOC_n; Vsc_n; Ifc; Pb_lp_n; Pfc; Pb; Psc; mdot];
end
