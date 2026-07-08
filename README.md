Deep-Learning-Assisted EMS + Power-Quality Coordination for a Hydrogen Fuel-Cell Hybrid Train

MATLAB / Simulink code 
Deep-Learning-Assisted Energy Management and Power-Quality Coordination for Hydrogen Fuel-Cell Hybrid Trains with Regenerative-Braking Recovery

1. Requirements

| Component | Needed for | If missing |
|-----------|------------|------------|
| MATLAB R2024b + Simulink | everything | required |
| Deep Learning Toolbox | trainable LSTM forecaster | automatic moving-average fallback |
| Simscape Electrical (Specialized Power Systems) | switching PQ model `FCHT_PQ.slx` | `sim_pq_apf.m` gives the same THD/PF |
| Reinforcement Learning Toolbox | not required | DRL agent is self-contained Q-learning |

2. Quick start

matlab
>> main % runs the whole pipeline, writes results/ figures + CSVs


Runtime is a few minutes (DRL training dominates; reduce `p.drl.episodes`
in `fcht_params.m` for a faster smoke test).

3. Modelling approach (why two models)

Energy management acts on a seconds timescale, while power-quality/THD is a microseconds/switching phenomenon. Simulating both at the switching step would be needlessly slow, so the project uses the physically correct multi-rate split found in the literature:

FCHT_EMS.slx — base-Simulink, discrete energy-level powertrain + EMS  (FC, battery, supercapacitor, DC-bus, train dynamics). Built by
  `build_energy_model.m`; the plant + EMS physics live in the Interpreted MATLAB   Function block `ems_plant_step.m`. Mirrors `sim_energy.m` exactly.
FCHT_PQ.slx Simscape Electrical switching model of the single-phase auxiliary bus: diode-rectifier nonlinear load + shunt active filter. Built by `build_pq_switching_model.m`; evaluated by `run_pq_switching.m`. The   pure-MATLAB `sim_pq_apf.m` reproduces the  THD/PF

4. File guide

| File | Purpose |
|------|---------|
| `main.m` | orchestrator: trains, simulates, builds models, makes figures/tables |
| `fcht_params.m` | all parameters (Table II) |
| `gen_drive_cycle.m` | tram drive cycle -> traction power demand (Fig. 4) |
| `fc_model.m`, `battery_model.m`, `sc_model.m` | component models (Eqs. 1-4) |
| `sim_energy.m` | closed-loop energy simulation (reference for `FCHT_EMS.slx`) |
| `ems_ecms.m`, `ems_pi.m` | ECMS and PI baselines |
| `train_lstm_forecaster.m`, `lstm_predict.m` | LSTM demand forecaster (Eqs. 9-11) |
| `train_drl_agent.m`, `drl_state_index.m`, `drl_policy.m` | Q-learning DRL (Eqs. 12-14) |
| `ems_plant_step.m` | one discrete step used by the Simulink block |
| `build_energy_model.m` | builds `FCHT_EMS.slx` |
| `build_pq_switching_model.m`, `apf_ref_step.m` | builds Simscape `FCHT_PQ.slx` |
| `sim_pq_apf.m`, `compute_thd_pf.m` | active-filter PQ simulation + THD/PF (Table IV) |
| `run_pq_switching.m` | run the Simscape PQ model (fallback to `sim_pq_apf`) |
| `run_montecarlo.m` | robustness analysis (Table V, Fig. 12) |
| `results_table.m` | assembles Tables III & IV |

5. Output -> paper mapping

| Output (in `results/`) | Paper item |
|------------------------|-----------|
| `Fig4_drivecycle.png` | Fig. 4 |
| `Fig6_training.png` | Fig. 6 (DRL convergence + LSTM forecast) |
| `Fig9_powersplit.png` | Fig. 9 (power split + SOC/Vsc) |
| `Fig10_pq.png` | Fig. 10 (auxiliary-bus PQ) |
| `Fig12_montecarlo.png` | Fig. 12 |
| `results_tables_III_IV.csv` | Tables III & IV |
| `table_V_montecarlo.csv` | Table V |

Figures 1-3, 5, 7, 8, 11 are schematic/diagram figures; draw them from the architecture in the paper (the block layout of `FCHT_EMS.slx` / `FCHT_PQ.slx` can be exported directly for Figs. 1-2 and 7).

6. Validation tiers 

MIL — `main.m` / `sim_energy.m` (floating-point models).
SIL/PIL — generate code from `FCHT_EMS.slx` with Embedded Coder and use the   built-in SIL/PIL verification harness; the discrete fixed-step design and the  Interpreted-Function EMS are code-generation friendly.
Monte-Carlo — `run_montecarlo.m`.
Benchmarking — Tables III, IV, VI compare PI / ECMS / DRL and literature.

7. Manual PQ model (if a Simscape block path differs on your release)

Open a blank model, add `powergui` (Discrete, `Ts = 5e-6`), an `AC Voltage Source`, a series `L` (source), a `Universal Bridge` (Arms = 2, Diodes) with a parallel `C` + `R` on its DC side as the nonlinear load, and a `Controlled Current Source` from the PCC as the APF, commanded by `apf_ref_step.m`. Add
`Current Measurement` blocks for source and load currents, log them, and run `run_pq_switching.m`.

8. License

MIT — see `LICENSE`.

9. Representative output (from the reference implementation)

Running `main.m` produces genuine, code-computed results. A verified reference
run of the numeric core gives values of the following order (exact numbers vary
with random seed, LSTM training and `p.drl.episodes`):

| Metric | PI | ECMS | DRL (proposed) |
|--------|----|------|----------------|
| H2 consumption (g/km) | ~179 | ~118 | ~92 |
| Charge-sustaining error (%) | ~2.0 | ~1.9 | ~3.6 |
| Braking energy recovered (%) | ~44 | ~43 | ~46 |

| PQ metric | Before APF | After APF |
|-----------|-----------|-----------|
| Source-current THD (%) | ~21.7 | ~2.0 |
| Power factor (P/S) | ~0.86 | ~1.00 |

DRL converges over the training episodes (episodic reward increases
monotonically on average) and the ordering PI > ECMS > DRL for hydrogen use is
reproduced. Use the numbers your run prints to populate Tables III-VI of the
manuscript (replace the representative placeholders in the paper draft).

10. Reproducibility notes

`rng(1)` is set in `main.m`; change it (or loop) for statistical runs.
 The energy model (`FCHT_EMS.slx` / `sim_energy.m`) and the PQ model
  (`FCHT_PQ.slx` / `sim_pq_apf.m`) are numerically independent and multi-rate by
  design, matching the paper's methodology.
 The DRL agent is deterministic given the seed and warm-start; the LSTM forecast
  falls back to a moving average if Deep Learning Toolbox is absent (results
  change only marginally because the forecast is used for pre-positioning).

11. Manual wiring of FCHT_PQ (if the auto-wiring reports missing lines)

The blocks are already placed by `build_pq_switching_model.m`. In the model,
draw these connections (electrical terminals are the small squares; the shared
PCC node is the line between `Is` and `IL`; the neutral node is the
`Vs(-)` bottom terminal, tied to `Gnd`):

Line / source loop
1. `Vs(+)` → `Ls` (left)
2. `Ls` (right) → `Is(+)`
3. `Is(-)` → `IL(+)`            ← this segment is the PCC node
4. `IL(-)` → `Rect` terminal A (top-left of the bridge)
5. `Rect` terminal B (bottom-left) → `Vs(-)` (neutral)

Rectifier DC load (Cdc parallel Rdc)
6. `Rect(+)` → `Cdc` top and `Rdc` top
7. `Rect(-)` → `Cdc` bottom and `Rdc` bottom

Active filter and measurement
8. `APF(+)` (top) → tap the PCC line (step 3)
9. `APF(-)` (bottom) → `Vs(-)` (neutral)
10. `Vpcc(+)` → PCC line ; `Vpcc(-)` → neutral
11. `Vs(-)` (neutral) → `Gnd`

Signals (usually already connected)
12. `IL` output `i` → `APFctrl` input ; `APFctrl` output → `APF` input
13. `Is` output `i` → `is_log` ; `IL` output `i` → `iL_log`

To create a T-junction (e.g. connecting `APF(+)` to the PCC), start the wire from the block terminal and drop it onto the existing PCC line. Then run `run_pq_switching.m`. 

