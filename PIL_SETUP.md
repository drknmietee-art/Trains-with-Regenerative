# PIL (Processor-in-the-Loop) Setup — genuine Fig. 11 and WCET for the manuscript

The MIL and SIL tiers need no hardware (`run_milsilpil.m` does both).
PIL is the only tier that produces a **citable measured worst-case execution
time (WCET)** — the number that replaces the old placeholder "62 µs" claim.
It requires a real embedded board.

## 1. What you need

| Item | Options | Notes |
|------|---------|-------|
| Board | TI LaunchPad F28379D (~$40) · STM32 Nucleo-H743ZI (~$30) · Raspberry Pi 4 | any board with a MathWorks support package |
| MATLAB add-ons | **Embedded Coder** + the board's *Embedded Coder Support Package* | Home/Academic licenses qualify |
| Cable | USB | power + serial PIL link |

Install the support package via **Add-Ons ▸ Get Hardware Support Packages**
(e.g. "Embedded Coder Support Package for TI C2000" or "... for STM32").

## 2. PIL run (MATLAB Coder route — matches `ems_step_sil.m`)

```matlab
p  = fcht_params;  S = load(fullfile('results','workspace.mat'),'Q'); Q = S.Q;
dc = gen_drive_cycle(p);
R  = sim_energy(dc, p, 'drl', [], Q);          % MIL reference + forecast
c  = ...                                        % same vector as run_milsilpil.m

cfg = coder.config('lib');
cfg.VerificationMode = 'PIL';
cfg.Hardware = coder.hardware('TI Delfino F2837xD Launchpad'); % or your board
cfg.CodeExecutionProfiling = true;              % <-- gives the WCET

codegen ems_step_sil -config cfg ...
    -args {zeros(8,1), int32(3), coder.typeof(Q), zeros(21,1)}

% Closed loop with the code executing ON THE BOARD:
SOC=p.bat.SOC0; Vsc=p.sc.V0; Ifc_prev=0; Pb_lp=0; piS=[0;0];
Pfc_pil=zeros(numel(dc.t),1);
for k=1:numel(dc.t)
    u=[dc.Pdem(k);R.Pfore(k);SOC;Vsc;Ifc_prev;Pb_lp;piS(1);piS(2)];
    y=ems_step_sil_pil(u,int32(3),Q,c);         % runs on target
    SOC=y(1);Vsc=y(2);Ifc_prev=y(3);Pb_lp=y(4);Pfc_pil(k)=y(5);piS=y(9:10);
end
clear ems_step_sil_pil                          % flushes profiling data

% Execution-time report (WCET in it):
report(getCoderExecutionProfile('ems_step_sil'), 'Units','Seconds')
```

## 3. Export for Fig. 11

```matlab
writematrix([dc.t Pfc_pil], fullfile('results','pil_trace.csv'));
% WCET from the profiling report, in microseconds, e.g.:
writematrix(57.3, fullfile('results','pil_wcet_us.txt'));
```

Then re-run `run_milsilpil.m` — it overlays the PIL trace, recomputes the
cross-tier deviation, and refreshes `results/Fig11_milsilpil.png` and
`results/fig11_metrics.csv`.

## 4. What goes in the paper

- **Fig. 11** ← `results/Fig11_milsilpil.png`
- Section IX text: "traces match within X% and the PIL-measured worst-case
  execution time is Y µs, within the 100 µs control step" — X and Y from
  `results/fig11_metrics.csv`. Report the numbers exactly as measured.
- If you skip PIL, keep the paper's wording at MIL/SIL only and list PIL as
  future work — do not cite a WCET without the board measurement.

## 5. Notes

- The Q-table (~882×11 doubles ≈ 78 kB) exceeds some MCU flash budgets; on
  small targets pass Q as `single` or store it in external flash. The
  Nucleo-H743 (2 MB flash) fits it comfortably.
- Keep `rng` seeds untouched so MIL/SIL/PIL all see the identical drive cycle.
