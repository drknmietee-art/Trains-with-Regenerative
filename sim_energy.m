function R = sim_energy(dc, p, mode, net, Q)
%SIM_ENERGY  Closed-loop energy-level simulation of the FC/battery/SC powertrain.
%  mode : 'pi' | 'ecms' | 'drl'.  net: trained LSTM ([]=fallback). Q: DRL table.
%  Reference simulator that FCHT_EMS.slx (build_energy_model.m) mirrors.
if nargin<4, net=[]; end
if nargin<5, Q=[]; end
Ts=p.sim.Ts_ems; t=dc.t; N=numel(t);

SOC=p.bat.SOC0; Vsc=p.sc.V0; mH2=0;
Ifc_prev=0; Pb_lp=0; stPI=struct();
alpha_lp=Ts/(Ts + 1/(2*pi*p.ecms.fc_lp));
[Pfc_a,Pb_a,Psc_a,SOC_a,Vsc_a,Ifc_a,mdot_a]=deal(zeros(N,1));
Estore=0; Etrac_pos=trapz(t,max(dc.Ptrac,0)); slew=0;

Pfore=local_forecast(dc.Pdem,p,net);

for k=1:N
    Pdem=dc.Pdem(k);
    switch mode
        case 'pi'
            [Pfc,stPI]=ems_pi(Pdem,SOC,stPI,p);
        case 'ecms'
            Pfc=ems_ecms(Pdem,SOC,p);
        case 'drl'
            s_idx=drl_state_index(Pdem,SOC,Pfore(k),p);
            a_idx=drl_policy(s_idx,Q,p);
            Pfc=(a_idx-1)/(p.drl.nAct-1)*p.fc.Pmax;
            if Pfore(k)<0, Pfc=0.5*Pfc; end        % forecast-aware regen easing
        otherwise, error('unknown mode');
    end
    Pfc=min(max(Pfc,0),p.fc.Pmax);

    % FC current-slew limit (durability) + consistent H2 recompute
    [Ifc,~]=fc_model(Pfc,p);
    dI=min(max(Ifc-Ifc_prev,-p.fc.dIdt_max*Ts),p.fc.dIdt_max*Ts);
    Ifc=Ifc_prev+dI; slew=slew+abs(dI);
    Pfc=min(max(Ifc*p.fc.Vnom,0),p.fc.Pmax);
    [~,mdot]=fc_model(Pfc,p); Ifc_prev=Ifc;

    % power split: SC handles transient, battery the mean
    Preq=Pdem-Pfc;
    Pb_lp=Pb_lp+alpha_lp*(Preq-Pb_lp);
    Pb=min(max(Pb_lp,-p.bat.Pmax),p.bat.Pmax);
    Psc=min(max(Preq-Pb,-p.sc.Pmax),p.sc.Pmax);

    % integrate storage states
    SOC=min(max(SOC-Pb*Ts/p.bat.E,p.bat.SOCmin),p.bat.SOCmax);
    Esc=min(max(0.5*p.sc.C*Vsc^2-Psc*Ts,0.5*p.sc.C*p.sc.Vmin^2),0.5*p.sc.C*p.sc.Vmax^2);
    Vsc=sqrt(2*Esc/p.sc.C);
    mH2=mH2+mdot*Ts;

    % braking-recovery accounting (energy into storage during braking)
    if dc.Ptrac(k)<0
        Estore=Estore+min(max(-(Pb+Psc),0),-dc.Ptrac(k))*Ts;
    end

    Pfc_a(k)=Pfc; Pb_a(k)=Pb; Psc_a(k)=Psc; SOC_a(k)=SOC;
    Vsc_a(k)=Vsc; Ifc_a(k)=Ifc; mdot_a(k)=mdot;
end

R.t=t; R.Pfc=Pfc_a; R.Pb=Pb_a; R.Psc=Psc_a; R.SOC=SOC_a; R.Vsc=Vsc_a;
R.Ifc=Ifc_a; R.mdot=mdot_a; R.Pfore=Pfore;
R.mH2_kg=mH2; R.dist_km=dc.dist/1000;
R.H2_g_per_km=(mH2*1000)/max(R.dist_km,eps);
R.SOC_err=max(abs(SOC_a-p.bat.SOCref));
R.recovery=100*Estore/max(Etrac_pos,eps);
R.slew=slew; R.mode=mode;
end

function Pf=local_forecast(Pdem,p,net)
N=numel(Pdem); Pf=zeros(N,1);
if ~isempty(net)
    try, Pf=lstm_predict(net,Pdem,p); return; catch, end
end
H=p.lstm.hor;
for k=1:N, j=min(k+H,N); Pf(k)=mean(Pdem(k:j)); end
end
