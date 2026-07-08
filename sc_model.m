function [Isc, Vsc] = sc_model(Psc, Vsc, p)
%SC_MODEL  Supercapacitor: power set-point -> current at present voltage.
Vsc = max(Vsc, 1);
Isc = Psc / Vsc;                       % Psc>0 discharge
end
