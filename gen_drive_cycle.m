function dc = gen_drive_cycle(p, seed)
%GEN_DRIVE_CYCLE  Synthetic tram drive cycle -> traction power demand (Fig. 4).
%  Fields: t, v (m/s), a (m/s^2), Ptrac (W, +motoring/-braking),
%          Pdem (W = Ptrac + Paux), dist (m).
if nargin < 2, seed = 0; end
rng(seed);
Ts = p.sim.Ts_ems;  T = p.sim.Tend;
t  = (0:Ts:T).';  N = numel(t);
vmax = 13.9;                                    % ~50 km/h
aMax = 0.6;  aMin = -0.9;                        % tram accel/brake limits

v = zeros(N,1);
S = @(a,b) (t>=a & t<b);
v(S(0,25))    = vmax*t(S(0,25))/25;
v(S(25,70))   = vmax;
v(S(70,92))   = vmax.*(1-(t(S(70,92))-70)/22);
v(S(92,102))  = 0;
v(S(102,127)) = vmax*(t(S(102,127))-102)/25;
v(S(127,160)) = vmax;
v(S(160,182)) = vmax.*(1-(t(S(160,182))-160)/22);
v(t>=182)     = 0;
v = max(v,0);
v = v + 0.10*(v>0.5).*sin(2*pi*0.3*t);          % mild jitter
v = max(v,0);

a = [0; diff(v)/Ts];
a = min(max(a,aMin),aMax);

Fres  = p.tr.A + p.tr.B*v + p.tr.C*v.^2;
Fgrad = p.tr.M*p.tr.g*sin(p.tr.grade);
Ftrac = p.tr.M*p.tr.delta*a + Fres.*(v>0.01) + Fgrad;

Pwheel = Ftrac.*v;
Ptrac  = zeros(N,1);  mot = Pwheel>=0;
Ptrac(mot)  = Pwheel(mot)/p.tr.eta_dt;
Ptrac(~mot) = Pwheel(~mot)*p.dc.eta_cnv*p.tr.eta_dt;

dc.t=t; dc.v=v; dc.a=a; dc.Ptrac=Ptrac;
dc.Pdem = Ptrac + p.tr.Paux;
dc.dist = trapz(t,v);
end
