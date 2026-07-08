function [THD, PF, I1] = compute_thd_pf(i, fs, f0)
%COMPUTE_THD_PF  THD (%) and distortion power factor of a current waveform.
%  Uses a Hann-windowed FFT with coherent-gain (sum-of-window) normalisation.
%  PF here is the distortion factor 1/sqrt(1+THD^2) (unity displacement);
%  the TRUE displacement-inclusive PF is computed from P/S in sim_pq_apf.m.
i = i(:); N = numel(i);
w = 0.5 - 0.5*cos(2*pi*(0:N-1).'/(N-1));
Y = fft(i.*w)/sum(w)*2;  mag = abs(Y(1:floor(N/2)));
f = (0:floor(N/2)-1).'*fs/N;
[~,k1] = min(abs(f-f0));  I1 = mag(k1);
band = 2;  harm = 0;
for h = 2:40
    [~,kh] = min(abs(f-h*f0));
    kh = max(min(kh,numel(mag)-band),1+band);
    harm = harm + max(mag(kh-band:kh+band))^2;
end
THD = 100*sqrt(harm)/max(I1,eps);
PF  = 1/sqrt(1+(THD/100)^2);
end
