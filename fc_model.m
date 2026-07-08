function [Ifc, mdotH2] = fc_model(Pfc, p)
%FC_MODEL  Fuel-cell stack current and hydrogen mass flow (Eqs. 1-2).
%  Efficiency-based PEM model: eta peaks at part load (~35%) and falls at
%  full load.  mdotH2 = Pfc /(eta*LHV);  Ifc = Pfc / Vnom (for slew limiting).
Pfc = max(min(Pfc, p.fc.Pmax), 0);
x   = min(max(Pfc/p.fc.Pmax, 1e-3), 1.0);
eta = p.fc.eta_max*(0.90 + 0.25*exp(-((x-0.35).^2)/0.06));
if Pfc > 0, mdotH2 = Pfc./(eta*p.h2.LHV); else, mdotH2 = 0; end
Ifc = Pfc / p.fc.Vnom;
end
