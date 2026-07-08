function iref = apf_ref_step(iL)
%APF_REF_STEP  Real-time harmonic-reference generator for the shunt APF.
%  Extracts the 50 Hz fundamental of the load current with a recursive
%  single-frequency projection and returns the harmonic content to inject.
global PQ_CTX
if isempty(PQ_CTX), PQ_CTX=struct('buf',zeros(1,400),'M',400,'w0',0,'k',0); end
persistent inited
if isempty(inited)
    p=evalin('base','fcht_params()'); %#ok<NASGU>
end
M=PQ_CTX.M; PQ_CTX.buf=[PQ_CTX.buf(2:end), iL];
n=(0:M-1); w0=2*pi*50/2e5;                 % f0/fs with fs=200 kHz (powergui Ts=5us)
cc=2*mean(PQ_CTX.buf.*cos(w0*n));
ss=2*mean(PQ_CTX.buf.*sin(w0*n));
fund=cc*cos(w0*(M-1))+ss*sin(w0*(M-1));
iref = iL - fund;                          % harmonic reference (APF injects this)
end
