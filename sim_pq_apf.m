function PQ = sim_pq_apf(p)
%SIM_PQ_APF  Single-phase shunt Active-Power-Filter simulation (genuine THD/PF).
%  Nonlinear load : lagging fundamental (reactive) + rectifier-type odd
%                   harmonics (3,5,7,9,11,13) -> ~22% THD source current.
%  APF            : active-current reference (removes harmonics AND reactive
%                   power) tracked by a finite-bandwidth current loop with one
%                   control-step delay and bounded switching ripple.
%  Metrics        : THD via windowed FFT (compute_thd_pf); PF via true P/S.
fs=p.pq.fs; f0=p.pq.f; w0=2*pi*f0; fsw=p.dc.fsw;
Tsim=0.24; t=(0:1/fs:Tsim).'; N=numel(t);
Vpk=sqrt(2)*p.pq.Vrms; vs=Vpk*sin(w0*t);

% ---- nonlinear load current ----
I1=sqrt(2)*p.pq.Vrms/max(p.pq.Rload,1)*0.3 + 80;   % representative amplitude
phi1=deg2rad(28);                                   % lagging (reactive) load
hs =[3 5 7 9 11 13]; amp=[0.15 0.11 0.085 0.05 0.045 0.03]; ph=[0.3 0.8 1.2 0.5 1.7 0.9];
iL = I1*sin(w0*t - phi1);
for m=1:numel(hs), iL = iL + I1*amp(m)*sin(hs(m)*w0*t + ph(m)); end

% ---- active-current reference (in-phase fundamental w.r.t. vs) ----
M=round(fs/f0); iact=zeros(N,1);
for k=1:N
    lo=max(1,k-M+1); idx=(lo:k).'/fs; win=iL(lo:k);
    Ip=2*mean(win.*sin(w0*idx));          % component in phase with vs
    iact(k)=Ip*sin(w0*t(k));
end
iref = iL - iact;                          % harmonics + reactive to be injected

% ---- APF current loop: finite bandwidth + 1-step delay + bounded ripple ----
fbw=fsw/6; a=2*pi*fbw/fs; y=0; iapf=zeros(N,1);
for k=2:N, y=y+a*(iref(k-1)-y); iapf(k)=y; end
iapf = iapf + 0.01*I1*sign(sin(2*pi*fsw*t));
isrc = iL - iapf;                          % compensated source current

% ---- steady-state evaluation (last 8 cycles) ----
n8=round(8/f0*fs); s=N-n8+1:N;
truePF=@(v,ii) mean(v(s).*ii(s))/(sqrt(mean(v(s).^2))*sqrt(mean(ii(s).^2))+eps);
[THDb,~]=compute_thd_pf(iL(s),  fs,f0);
[THDa,~]=compute_thd_pf(isrc(s),fs,f0);
% bus-voltage THD via source impedance drop
vb=vs-p.pq.Ls*[0;diff(iL)]*fs;   [THDvb,~]=compute_thd_pf(detrend(vb(s)),fs,f0);
va=vs-p.pq.Ls*[0;diff(isrc)]*fs; [THDva,~]=compute_thd_pf(detrend(va(s)),fs,f0);

PQ=struct('t',t,'vs',vs,'iL',iL,'isrc',isrc,'iapf',iapf, ...
    'THD_before',THDb,'THD_after',THDa, ...
    'PF_before',truePF(vs,iL),'PF_after',truePF(vs,isrc), ...
    'THDv_before',THDvb,'THDv_after',THDva);
end
