function y = ems_step_sil(u, mode, Q, c) %#codegen
%EMS_STEP_SIL  Codegen-compatible single step of the supervisory EMS + plant.
%  Self-contained (no globals, no persistent, no strings) so MATLAB Coder /
%  Embedded Coder can generate C for SIL / PIL verification (Fig. 11).
%
%  u    = [Pdem; Pfore; SOC; Vsc; Ifc_prev; Pb_lp; piPfc; piI]   (8x1)
%  mode = int32: 1 = PI, 2 = ECMS, 3 = DRL
%  Q    = trained Q-table (nSOC*nPdem*2 x nAct), zeros if untrained
%  c    = parameter vector, see PARAM MAP below (built by run_milsilpil.m)
%  y    = [SOC_n; Vsc_n; Ifc; Pb_lp_n; Pfc; Pb; Psc; mdot; piPfc_n; piI_n]
%
%  PARAM MAP (c):
%   1 Ts_ems   2 fc.Pmax   3 fc.Vnom   4 fc.dIdt_max  5 fc.eta_max
%   6 h2.LHV   7 bat.E     8 bat.Pmax  9 bat.SOCmin  10 bat.SOCmax
%  11 bat.SOCref 12 sc.C  13 sc.Vmin  14 sc.Vmax     15 sc.Pmax
%  16 ecms.fc_lp 17 ecms.s 18 ecms.kSOC 19 drl.nSOC  20 drl.nPdem 21 drl.nAct
%
%  Numerically mirrors sim_energy.m / ems_plant_step.m (drl branch exactly).

Ts   = c(1);  fcPmax = c(2);  fcVnom = c(3);  dIdt = c(4);
SOCref = c(11);
Pdem = u(1); Pfore = u(2); SOC = u(3); Vsc = u(4);
Ifc_prev = u(5); Pb_lp = u(6); piPfc = u(7); piI = u(8);

% ---------------- EMS: FC power reference ----------------
Pfc = 0; piPfc_n = piPfc; piI_n = piI;
if mode == int32(1)                                     % PI baseline
    Kp = 0.5; Ki = 0.04;
    e = SOCref - SOC;
    piI_n = piI + e*Ts;
    if Pdem > 0, Pref = max(Pdem,0) + (Kp*e + Ki*piI_n)*fcPmax; else, Pref = 0; end
    tau = 2.5;
    piPfc_n = piPfc + (Pref - piPfc)*Ts/tau;
    Pfc = min(max(piPfc_n,0), fcPmax);
elseif mode == int32(2)                                 % ECMS
    if Pdem > 0
        s = c(17)*(1 + c(18)*(SOCref - SOC));
        best = inf; Pbest = 0;
        for i = 0:40
            Pf = fcPmax*i/40;
            md = local_h2(Pf, c);
            meq = md + s/c(6)*(Pdem - Pf);
            if meq < best, best = meq; Pbest = Pf; end
        end
        Pfc = Pbest;
    end
elseif mode == int32(3)                                 % DRL (proposed)
    nSOC = c(19); nPdem = c(20); nAct = c(21);
    sBin = min(max(round((SOC - c(9))/(c(10)-c(9))*(nSOC-1)),0),nSOC-1);
    Pn   = min(max(Pdem/fcPmax,0),1);
    dBin = min(max(round(Pn*(nPdem-1)),0),nPdem-1);
    fBit = double(Pfore < 0);
    idx  = sBin*nPdem + dBin + 1 + fBit*(nSOC*nPdem);
    a = round((nAct+1)/2);                              % untrained fallback
    if any(Q(:) ~= 0)
        best = -inf;
        for j = 1:size(Q,2)
            if Q(idx,j) > best, best = Q(idx,j); a = j; end
        end
    end
    Pfc = (a-1)/(nAct-1)*fcPmax;
    if Pfore < 0, Pfc = 0.5*Pfc; end
end
Pfc = min(max(Pfc,0), fcPmax);

% ------------- FC slew limit + consistent H2 -------------
Ifc = Pfc / fcVnom;
dI  = min(max(Ifc - Ifc_prev, -dIdt*Ts), dIdt*Ts);
Ifc = Ifc_prev + dI;
Pfc = min(max(Ifc*fcVnom,0), fcPmax);
mdot = local_h2(Pfc, c);

% ------------- power split: battery mean / SC transient -------------
Preq = Pdem - Pfc;
aLP  = Ts/(Ts + 1/(2*pi*c(16)));
Pb_lp_n = Pb_lp + aLP*(Preq - Pb_lp);
Pb  = min(max(Pb_lp_n, -c(8)), c(8));
Psc = min(max(Preq - Pb, -c(15)), c(15));

% ------------- storage state update -------------
SOC_n = min(max(SOC - Pb*Ts/c(7), c(9)), c(10));
Esc   = min(max(0.5*c(12)*Vsc^2 - Psc*Ts, 0.5*c(12)*c(13)^2), 0.5*c(12)*c(14)^2);
Vsc_n = sqrt(2*Esc/c(12));

y = [SOC_n; Vsc_n; Ifc; Pb_lp_n; Pfc; Pb; Psc; mdot; piPfc_n; piI_n];
end

function mdot = local_h2(Pfc, c)
% Efficiency-based PEM H2 mass flow, identical to fc_model.m
Pfc = max(min(Pfc, c(2)), 0);
x   = min(max(Pfc/c(2), 1e-3), 1.0);
eta = c(5)*(0.90 + 0.25*exp(-((x-0.35)^2)/0.06));
if Pfc > 0, mdot = Pfc/(eta*c(6)); else, mdot = 0; end
end
