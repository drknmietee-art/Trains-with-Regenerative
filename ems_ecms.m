function Pfc = ems_ecms(Pdem, SOC, p)
%EMS_ECMS  Equivalent-Consumption-Minimization power split (FC set-point).
%  Regen (Pdem<=0) -> FC idle.  Adaptive equivalence factor s(SOC) enforces
%  charge sustaining: s rises when SOC is low (favour FC), falls when high.
if Pdem <= 0, Pfc = 0; return; end
s = p.ecms.s*(1 + p.ecms.kSOC*(p.bat.SOCref - SOC));
Pgrid = linspace(0, p.fc.Pmax, 41); best = inf; Pfc = 0;
for Pf = Pgrid
    [~, md] = fc_model(Pf, p);
    meq = md + s/p.h2.LHV*(Pdem - Pf);
    if meq < best, best = meq; Pfc = Pf; end
end
end
