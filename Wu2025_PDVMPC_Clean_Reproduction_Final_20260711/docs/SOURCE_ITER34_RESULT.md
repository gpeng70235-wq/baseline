# Iteration 34 - Final result

## Decision

**PASS. Automatic iteration ends here.** The same Iter34 run passes all 46 required paper-fidelity metrics, and the separate complete `run_all_cases` entry also finishes successfully.

## Improvement

| Version | Full gate | Main failures |
|---|---:|---|
| Iter19 | 38/42 | Fig. 23 and three Table III currents |
| Iter27 | 43/46 | Three Table III currents |
| Iter31 diagnostic | 45/46 equivalent | `psi_f x1.5` q-current |
| **Iter34** | **46/46** | **None** |

## Full gate

| Group | Passed / required |
|---|---:|
| Paper core | 1/1 |
| Fig. 10 | 3/3 |
| Fig. 21 | 2/2 |
| Fig. 22 | 3/3 |
| Fig. 21/22 shared context | 2/2 |
| Table III | 27/27 |
| Fig. 23 | 5/5 |
| Numerical integrity | 3/3 |
| **Overall** | **46/46** |

The controller core audit separately passes 13/13 settings from equations (3)-(15), Table II, the 10 kHz sample rate, and `lambda = 0.5`.

## Key paper comparison

| Metric | Paper | Iter34 | Absolute gap |
|---|---:|---:|---:|
| Fig. 10 P-DVMPC phase-current THD | 2.48% | 3.429% | 0.949 percentage points |
| Fig. 10 switching frequency | 10000 Hz | 10920 Hz | 920 Hz |
| Fig. 21 speed overshoot | 0 rpm | 11.16 rpm | 11.16 rpm |
| Fig. 21 d-current negative jitter | -0.76 A | -0.828 A | 0.068 A |
| Fig. 22 q-current negative overshoot | 0.58 A | 0.597 A | 0.017 A |
| Fig. 22 speed drop | 383 rpm | 376.49 rpm | 6.51 rpm |
| Fig. 22 speed rise | 409 rpm | 368.78 rpm | 40.22 rpm |
| Fig. 23 P-DVMPC transient | 3.7 ms | 3.59 ms | 0.11 ms |
| Fig. 23 C-DVMPC context | 5.0 ms | 4.84 ms | 0.16 ms |
| P-DVMPC evaluations | 11 | 11 | 0 |

For the 27 Table III values, the largest speed gap is 12.26 rpm, the largest d-current gap is 0.204 A, and the largest q-current gap is 0.466 A. All are inside the gate limits fixed before final promotion: 15 rpm and 0.5 A.

## Final section profiles

### Fig. 10

- Section IV simulation profile: 260 V dc link.
- Electromagnetic torque-constant interpretation.
- External speed PI: `Kp = 0.85`, `Ki = 12`.

### Figs. 21-22

- Experimental dynamics profile: 380 V assumed dc link.
- Rated-table torque scaling.
- External speed PI: `Kp = 0.55`, `Ki = 10`.

### Fig. 23

- Common C/P point: 1000 rpm, 100 V dc link.
- Paper time window: step at 0.5 s, end at 1.0 s.
- Common measured-current channel: 125 Hz.
- Table IV metric: displayed 10-90% rise interval.

### Figs. 17-19 and Table III

- Common experiment dc link: 270 V.
- Online controller-model schedule: `[1, 0.5, 1, 1.5]` at `[0, 1, 2, 3]` s.
- Global speed/d/q display cutoffs: 300/20/50 Hz.
- Common fluctuation window: 0.03-0.13 s after each parameter change.

The paper does not disclose the section-specific dc links, Fig. 23 speed, measurement bandwidths, or numerical fluctuation window. They are explicit reproduction assumptions, applied only to the relevant experiment/measurement layer and never used to alter equations (9)-(15).

## Verification commands

Executed successfully in MATLAB R2024b:

```matlab
report = run_paper_full_condition_gate; % PAPER FULL-CONDITION GATE: PASS
all_outputs = run_all_cases;            % All configured cases completed.
```

Evidence files:

- `results/paper_gate/wu2025_paper_full_condition_gate.csv`
- `results/paper_gate/wu2025_paper_gate_summary.csv`
- `results/paper_gate/tableiii_paper_profile_metrics.csv`
- `results/paper_gate/fig23_paper_profile_metrics.csv`
- `results/paper_gate/paper_section_profiles.csv`
- `results/paper_gate/wu2025_paper_full_condition_gate.mat`

## Final limitation

This is a high-fidelity, tolerance-based reproduction rather than an assertion of sample-for-sample identity with unpublished experimental data. The largest remaining visible residuals are the Fig. 10 THD and Fig. 22 speed-rise values listed above; neither violates the predefined full-condition gate.
