function [Ib, Vb] = battery_model(Pb, SOC, p)
%BATTERY_MODEL  Thevenin battery: power set-point -> current and terminal V.
%  Pb>0 discharge.  Uses simple OCV(SOC).
Voc = p.bat.Vnom*(0.90 + 0.20*SOC);    % linearised OCV
% Pb = Vb*Ib, Vb = Voc - Rint*Ib -> Rint*Ib^2 - Voc*Ib + Pb = 0
a = p.bat.Rint; b = -Voc; c = Pb;
disc = max(b^2 - 4*a*c, 0);
Ib = (-b - sqrt(disc))/(2*a);
Vb = Voc - p.bat.Rint*Ib;
end
