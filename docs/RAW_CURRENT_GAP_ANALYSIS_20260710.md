# Raw Current Gap Analysis - 2026-07-10

This note records the stricter raw-sample comparison after the user pointed
out that the unfiltered rows in `paper_vs_current_figure_metrics.csv` are
still far from the Wu 2025 paper labels.

## Current Default Variant

```matlab
inverter.Vdc = 180;
control.lambda = 0.5;
control.speed_kp = 0.8;
control.speed_ki = 20.0;
control.wu_duration_g2_scale = 12.0;
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_split';
```

## Direct Paper-Figure Gap

Result file:

```text
results/paper_figure_metrics/paper_vs_current_figure_metrics.csv
```

| Metric | Paper target | Current raw | Raw gap | Current plot50 | plot50 gap |
|---|---:|---:|---:|---:|---:|
| Fig.21 speed overshoot | 0 rpm | 0 rpm | 0 rpm | 0 rpm | 0 rpm |
| Fig.21 d-axis negative jitter | -0.76 A | -5.1468 A | -4.3868 A | -0.7707 A | -0.0107 A |
| Fig.22 q-axis negative overshoot | 0.58 A | 5.0144 A | +4.4344 A | 0.5638 A | -0.0162 A |
| Fig.22 speed drop | 383 rpm | 392.08 rpm | +9.08 rpm | n/a | n/a |
| Fig.22 speed rise | 409 rpm | 390.28 rpm | -18.72 rpm | n/a | n/a |
| Mean switching frequency | about 10 kHz | 9.524 kHz | -0.476 kHz | n/a | n/a |
| Mean eval count | 11 | 11 | 0 | n/a | n/a |

Conclusion:

- The speed labels and evaluation count are close.
- The unfiltered raw dq-current labels are not close.
- The previous "close" statement only holds for the documented paper-plot /
  measurement-bandwidth interpretation, not for raw 10 kHz current samples.

## Strict Full-Case Gap

Result file:

```text
results/strict_full/wu2025_strict_full_metrics.csv
```

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval | Main issue |
|---|---:|---:|---:|---:|---:|---|
| paper steady 3000 rpm / 8 Nm | 3.0004 | 6.0953 | 3.6336 | 9556.2 | 11 | dq current p-p about 10 A |
| paper speed step 2500->3000 rpm / 8 Nm | 3.0049 | 3.7758 | 3.7032 | 9525.5 | 11 | speed p-p 51.1 rpm, dq p-p about 10 A |
| paper load step 0->14 Nm / 3000 rpm | 3.0193 | 1.6692 | 3.9773 | 8925.8 | 11 | speed p-p 149.9 rpm, iq p-p 11.05 A |

The strict load-step case remains partial because broad-window speed p-p is
large, even though the Fig.22 label-style drop/rise values are close.

## What Was Tried Today

### 1. Raw current parameter sweep

Script:

```text
diagnostics/run_raw_current_gap_sweep.m
```

Best raw row:

| Vdc | Kp | Ki | g2 scale | raw Fig.21 id jitter | raw Fig.22 q overshoot | speed drop | speed rise | switching |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 160 V | 0.8 | 20 | 16 | -4.4405 A | 4.4625 A | 389.88 rpm | 405.53 rpm | 9002.9 Hz |

Judgement:

- Raw current improved from about 5.1 A to about 4.4 A.
- This is still far from -0.76 A / 0.58 A.
- It worsens the plot50 q-axis match and strict load-step validation, so it
  was not promoted.

### 2. Raw formula interpretation sweep

Script:

```text
diagnostics/run_raw_formula_interpretation_sweep.m
```

Tested:

- one-step delay compensation vs ignored delay
- prediction error from sampled current vs delay-compensated current
- second-vector error models
- duration using tracking cost vs total cost
- g2 duration scaling
- Vdc 160/180

Best raw rows were still around:

```text
raw Fig.21 id jitter: about -4.35 to -4.66 A
raw Fig.22 q overshoot: about 4.34 to 4.46 A
```

Judgement:

- Formula-interpretation changes do not close the raw-current gap.
- One-step delay compensation was generally worse for the current implementation and timing assumptions.

## Likely Cause

The gap is consistent with finite two-level inverter voltage action at 10 kHz.

Using the current paper-parameter scale:

```text
Vdc = 180 V
active vector magnitude about 2/3 * Vdc = 120 V
L = 1.5 mH
Ts = 100 us
```

Even a tens-of-microseconds pulse can create current movement on the order of:

```text
Delta i ~= V / L * Delta t
        ~= 120 / 0.0015 * 50e-6
        ~= 4 A
```

This is the same order as the observed raw current gap. Therefore, under a
piecewise switching simulation, raw control-sample current ripple of several
amps is physically plausible. The Wu paper's displayed -0.76 A / 0.58 A labels
are more consistent with measured/displayed current traces after bandwidth
limiting, not with every raw internal sample.

## Current Honest Status

Do not claim:

```text
Raw 10 kHz dq-current samples strictly match the Wu paper labels.
```

Claim:

```text
The Wu 8+3 P-DVMPC structure, speed labels, evaluation count, and near-10 kHz
switching are reproduced. The paper figure current labels match only under a
documented measurement/display bandwidth interpretation. Raw dq-current ripple
remains several amps.
```

## Recommended Next Step

Further blind tuning within the current 2L-VSI / 10 kHz / 1.5 mH / 11-eval
Wu structure is unlikely to reduce raw current labels to 0.6 A.

The next high-fidelity path should be one of:

1. Implement an explicit current-sensor / oscilloscope display bandwidth model
   and report measured currents separately from controller internal currents.
2. Re-check the paper's plotted dq-current signal extraction method, because
   the figure labels may not represent raw controller samples.
3. If strict raw-sample matching is mandatory, document that this requires a
   model/parameter departure, such as much larger effective inductance or a
   different modulation/sampling representation, which is outside the current
   literal paper parameter set.
