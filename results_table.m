function T = results_table(Rpi, Rec, Rdl, PQ)
%RESULTS_TABLE  Assemble the paper's headline metrics (Tables III & IV).
Metric = {'H2 consumption (g/km)';'Charge-sustaining error (%)'; ...
          'Braking energy recovered (%)';'Source-current THD (%)'; ...
          'Power factor'};
PI    = [Rpi.H2_g_per_km; 100*Rpi.SOC_err; Rpi.recovery; PQ.THD_before; PQ.PF_before];
ECMS  = [Rec.H2_g_per_km; 100*Rec.SOC_err; Rec.recovery; NaN;            NaN];
DRL   = [Rdl.H2_g_per_km; 100*Rdl.SOC_err; Rdl.recovery; PQ.THD_after;  PQ.PF_after];
T = table(Metric, PI, ECMS, DRL);
end
