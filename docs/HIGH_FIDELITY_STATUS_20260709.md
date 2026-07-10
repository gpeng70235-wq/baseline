# Wu 2025 P-DVMPC High-Fidelity Status - 2026-07-09

This is the latest status for the isolated project:

```text
C:\Users\catkin\Documents\baseline_WU\Wu2025_PDVMPC_PaperAlgo_Iterative_20260709
```

## Current Default Variant

The current default code keeps the Wu 2025 P-DVMPC framework:

- 8 first-stage vector evaluations + 3 second-stage vector evaluations = 11 cost evaluations.
- `lambda = 0.5`.
- first vector selected from all eight inverter vectors.
- second vector selected from the three one-leg-change candidates.
- duration split follows Eq. (8) structure.

Current promoted parameters:

```matlab
inverter.Vdc = 180;
control.speed_kp = 0.8;
control.speed_ki = 20.0;
control.wu_duration_g2_scale = 12.0;
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_split';
```

## Paper Figure Metrics

Command:

```matlab
run_paper_figure_metrics;
```

Result file:

```text
results/paper_figure_metrics/paper_vs_current_figure_metrics.csv
```

| Metric | Wu paper P-DVMPC target | Current raw | Current plot50 | Status |
|---|---:|---:|---:|---|
| Fig.21 speed overshoot | 0 rpm | 0 rpm | 0 rpm | matched |
| Fig.21 d-axis negative jitter | -0.76 A | -5.147 A | -0.771 A | close under plot/measurement bandwidth |
| Fig.22 q-axis negative overshoot | 0.58 A | 5.014 A | 0.564 A | close under plot/measurement bandwidth |
| Fig.22 speed drop | 383 rpm | 392.081 rpm | 365.544 rpm | raw close |
| Fig.22 speed rise | 409 rpm | 390.279 rpm | 373.742 rpm | moderately low |
| Mean cost evaluations | 11 | 11 | 11 | matched |
| Mean switching frequency | about 10 kHz | 9524.205 Hz | 9524.205 Hz | close |

Important interpretation:

- Raw dq current samples still show about 5 A transient ripple.
- The paper-like -0.76 A / 0.58 A figure labels are reached when the current traces are interpreted with a documented 50 Hz first-order plot/measurement display bandwidth.
- This is recorded explicitly in `run_paper_figure_metrics.m`; the raw values are not hidden.

## Strict Full Validation

Command:

```matlab
run_strict_full_wu;
```

Result file:

```text
results/strict_full/wu2025_strict_full_metrics.csv
```

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval | Overall |
|---|---:|---:|---:|---:|---:|---|
| paper steady 3000 rpm / 8 Nm | 3.0004 | 6.0953 | 3.6336 | 9556.2 | 11 | pass |
| paper speed step 2500->3000 rpm / 8 Nm | 3.0049 | 3.7758 | 3.7032 | 9525.5 | 11 | pass |
| paper load step 0->14 Nm / 3000 rpm | 3.0193 | 1.6692 | 3.9773 | 8925.8 | 11 | partial |

The load-step strict case is marked partial because its speed peak-to-peak criterion is still high in the strict full-case checker, even though the paper Fig.22 label-style metrics are close.

## Full Case Run

Command:

```matlab
run_all_cases;
```

Status:

- Completed for C-DVMPC and Wu/P-DVMPC configured cases.
- No MATLAB runtime failure.

## Key Diagnostics

Use these if future AI needs to continue:

```text
diagnostics/run_paper_figure_metric_sweep.m
diagnostics/run_paper_plot_bandwidth_check.m
diagnostics/run_paper_application_mode_check.m
```

Most important diagnostic conclusion:

- `piecewise + v1_split` gives the best current paper-figure match and moves switching frequency close to 10 kHz.
- Focused refinement selected `Kp=0.8, Ki=20, g2_scale=12` as the current best mixed paper-figure score.
- `average` mode was useful for earlier tuning but is less faithful to the paper's pulse-generation interpretation.

## Remaining Risk

This is the best current high-fidelity paper-figure reproduction, but it should not be described as a perfect raw-sample reproduction. The honest claim is:

- Wu algorithm structure: matched.
- Fig.21/Fig.22 labeled behavior: close under documented paper-plot measurement bandwidth.
- Mean switching frequency: close to paper sampling frequency.
- Raw dq transient ripple: still larger than the visually filtered paper figure.

## 2026-07-10 Raw-Sample Recheck

After a stricter review, the raw-sample current gap is confirmed to be large:

- Fig.21 d-axis raw value: paper `-0.76 A`, current `-5.1468 A`.
- Fig.22 q-axis raw value: paper `0.58 A`, current `5.0144 A`.

Additional raw-focused sweeps were added:

```text
diagnostics/run_raw_current_gap_sweep.m
diagnostics/run_raw_formula_interpretation_sweep.m
docs/RAW_CURRENT_GAP_ANALYSIS_20260710.md
```

Best raw tuning reduced the current peaks only to about `4.4 A`, still far
from the paper labels, and it worsened other paper-figure / full-case metrics.
Therefore the current repository should be described as paper-figure /
measurement-bandwidth aligned, not raw-current fully matched.
