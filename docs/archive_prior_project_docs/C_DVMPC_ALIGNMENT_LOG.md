# C-DVMPC Alignment Log

## 2026-07-09 - Attempt 001: Pair Set Alignment

### Goal

Align the C-DVMPC baseline with Wu 2025's statement that conventional DV-MPC uses `C(8,2)-1 = 27` vector combinations and `54` cost-function calculations.

### Initial Implementation Issue

The first C-DVMPC implementation used seven voltage choices `u0..u6`, allowed repeated pairs, and excluded `u0-u0`. This also produced 27 combinations, but it did not match the paper wording as closely because the paper discusses switching-state combinations and gives examples such as `(u2,u5) = (010,101)`.

### Change

Changed `controllers/c_dvmpc/c_dvmpc_controller.m` to use:

- all unordered pairs of the eight switching states `u0..u7`
- exclude only `u0-u7`, because both are zero voltage states
- total combinations: `C(8,2)-1 = 27`
- total single-vector cost evaluations: `54`

### MATLAB Verification

Commands:

```matlab
run_smoke_test
run_paper_case_comparison
```

Both completed successfully.

## 2026-07-09 - Attempt 009: High-Fidelity Torque-Ripple Reproduction Check

### Goal

Try to close the remaining gap: Wu/P-DVMPC torque p-p is still higher than C-DVMPC although RMSE, THD, switching frequency, and cost count already match the paper trend.

### Diagnostics Added

Added:

```matlab
run_highres_torque_diagnostics
```

This replays the paper-like cases and logs torque/iq/speed at `Ts_simulation = 10 us`, not only at the 100-us control sampling instants.

### High-Resolution Finding

The torque p-p mismatch is real in this reproduction:

- control-sample torque p-p and 10-us high-resolution torque p-p show the same direction;
- detrended high-frequency `iq` and torque ripple are also higher for Wu/P-DVMPC;
- therefore the mismatch is not caused only by the metric window or by sampling at control instants.

### Additional Paper-Internal Tests

1. Prediction voltage angle:
   - `current`
   - `half_step_ahead`
   - `one_step_ahead`
   - `two_step_ahead`

2. Previous voltage for one-step delay:
   - `last_vector`
   - `equivalent`

3. First-vector selection:
   - `total_cost` from Eq. (15)
   - `tracking_cost` from Eq. (6)

### Decisions

Kept:

```matlab
control.prediction_voltage_angle_mode = 'one_step_ahead';
sim.previous_dual_voltage_mode = 'last_vector';
control.wu_first_selection_mode = 'total_cost';
```

Rejected:

- `half_step_ahead` and `two_step_ahead`: did not improve the overall torque/RMSE/THD tradeoff.
- `previous_dual_voltage_mode = equivalent`: made C-DVMPC too strong and degraded the relative Wu/P-DVMPC paper trend.
- `wu_first_selection_mode = tracking_cost`: worsened Wu/P-DVMPC RMSE, THD, torque p-p, and switching frequency relative to `total_cost`.

### Current Best Default

```matlab
control.lambda = 1.0;
control.wu_first_selection_mode = 'total_cost';
control.wu_prediction_error_mode = 'v1_minus_delay_compensated';
control.wu_second_error_model = 'delta_voltage_with_c';
control.wu_duration_g1_mode = 'total_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.prediction_voltage_angle_mode = 'one_step_ahead';
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_then_v2';
sim.previous_dual_voltage_mode = 'last_vector';
```

### Current Assessment

High-fidelity match achieved for:

- computational burden
- switching frequency trend
- current RMSE trend
- current THD trend
- paper operating cases

High-fidelity match not yet achieved for:

- raw torque p-p / high-frequency `iq` ripple

No tested paper-faithful interpretation has reduced Wu/P-DVMPC torque p-p below C-DVMPC without breaking a stronger paper trend such as RMSE, THD, switching frequency, or computational burden.

### Paper-Condition Results After Change

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 7.1516 | 9.3931 | 5.3980 | 11270.16 | 54 |
| steady 3000 rpm 8 Nm | Wu | 7.7229 | 6.3167 | 10.9326 | 8118.09 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 7.1665 | 5.4904 | 7.9174 | 11252.83 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu | 7.9882 | 7.1414 | 15.6047 | 8218.05 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 6.8465 | 2.9858 | 7.0952 | 10711.72 | 54 |
| load 0->14 Nm 3000 rpm | Wu | 8.3400 | 5.1641 | 13.6878 | 7891.51 | 11 |

### Interpretation

Improved alignment:

- C-DVMPC now clearly has higher switching frequency than Wu/P-DVMPC.
- C-DVMPC now keeps the paper-level `54` cost evaluations.
- Wu keeps the low-burden `11` evaluations.

Still not aligned:

- C-DVMPC current and torque quality is too good relative to Wu in speed/load transient cases.
- In the paper, P-DVMPC should have lower current ripple and better dynamic behavior than C-DVMPC.

### Current Conclusion

The pair-set interpretation was a valid correction. It supports the idea that input operating conditions are not the main blocker for switching-frequency comparison. The remaining mismatch is more likely in:

- C-DVMPC vector order / pulse sequencing
- C-DVMPC exact cost-combination rule
- Wu controller detail
- paper-hidden implementation details such as speed PI and current-limit convention

### Next Alignment Target

Test C-DVMPC sequence/order interpretations:

- fixed pair order as enumerated
- lower-cost vector first
- higher-cost vector first
- order that follows paper Fig. 2 switching-pattern table if reconstructed

Acceptance criterion:

- keep `27` combinations and `54` cost evaluations
- do not change motor parameters or Wu controller
- C-DVMPC should remain high switching and become no better than Wu in current/torque quality under paper-like cases

## 2026-07-09 - Attempt 002: Sequence Order Retest

### Goal

Check whether the order of the two selected vectors explains why C-DVMPC current/torque quality is still too good compared with Wu.

### Variants

Tested under paper-like cases:

- `enumerated`
- `reverse`
- `lower_cost_first`
- `higher_cost_first`

### MATLAB Command

```matlab
run_c_dvmpc_alignment_retest
```

### Results

| Order mode | Mean RMSE [A] | Mean torque p-p [N*m] | Mean avg switching [Hz] | Eval count |
| --- | ---: | ---: | ---: | ---: |
| enumerated | 7.0548 | 6.8035 | 11078.24 | 54 |
| reverse | 7.0384 | 6.8744 | 10996.93 | 54 |
| lower_cost_first | 7.0355 | 6.6124 | 10600.20 | 54 |
| higher_cost_first | 7.0414 | 6.7826 | 10637.52 | 54 |

### Interpretation

Sequence order changes switching frequency by several hundred Hz, but it does not make C-DVMPC visibly worse in current/torque behavior. The baseline remains too strong compared with the paper trend where P-DVMPC should have better current ripple and transient behavior.

### Current Conclusion

Sequence order is not the primary alignment blocker.

### Next Alignment Target

The next likely issue is the exact C-DVMPC combination scoring rule. Current code selects a pair by minimizing the predicted current error of the synthesized average vector. The paper text says conventional DV-MPC selects `Vopt1` and `Vopt2` by Eq. (6), then uses Eq. (8) for duration. A stricter interpretation may select the two vectors by individual Eq. (6) costs before synthesizing, rather than by a final synthesized-vector cost.

## 2026-07-09 - Attempt 003: Fast C-DVMPC Baseline Alignment Sweep

### Goal

Produce an urgent, usable C-DVMPC control-group result that is closer to the paper trend without manually iterating MATLAB runs.

### Change

Added C-DVMPC pair-selection modes in `controllers/c_dvmpc/c_dvmpc_controller.m`:

- `synthesized_cost`
- `sum_individual_costs`
- `duration_weighted_individual_costs`
- `worst_individual_cost`
- `first_vector_priority`
- `second_vector_priority`

Added `run_c_dvmpc_fast_alignment.m` to sweep the above selection modes and sequence-order modes under the paper-like cases.

Set the project default C-DVMPC baseline in `config/control_params.m` to:

```matlab
control.c_dvmpc_selection_mode = 'sum_individual_costs';
control.c_dvmpc_order_mode = 'enumerated';
```

This is the stricter Eq. (6) interpretation: select a vector pair using the two individual single-vector current-tracking costs, then compute the duty split with Eq. (8).

### MATLAB Commands

```matlab
run_c_dvmpc_fast_alignment
run_paper_case_comparison
run_smoke_test
```

All completed successfully.

### Selected Default Result

Standard paper-case comparison after changing the default C-DVMPC selection mode:

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 7.4348 | 13.9170 | 5.3301 | 10851.66 | 54 |
| steady 3000 rpm 8 Nm | Wu/P-DVMPC | 7.7229 | 6.3167 | 10.9326 | 8118.09 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 7.2827 | 5.4593 | 7.7479 | 10871.65 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu/P-DVMPC | 7.9882 | 7.1414 | 15.6047 | 8218.05 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 7.4650 | 4.9647 | 9.2736 | 10741.04 | 54 |
| load 0->14 Nm 3000 rpm | Wu/P-DVMPC | 8.3400 | 5.1641 | 13.6878 | 7891.51 | 11 |

### What Is Aligned

- C-DVMPC has the paper-level `27` combinations and `54` cost evaluations.
- Wu/P-DVMPC keeps `11` cost evaluations.
- C-DVMPC switching frequency is consistently higher than Wu/P-DVMPC by about `1.32x` to `1.36x`.
- In the speed-step case, the selected C-DVMPC variant has larger peak speed error than Wu/P-DVMPC, matching the paper's qualitative statement that C-DVMPC has larger overshoot during speed variation.

### What Is Still Not Aligned

- C-DVMPC current RMSE and torque ripple are still better than the current Wu/P-DVMPC implementation in all three paper-like cases.
- Therefore, the remaining mismatch is not solved by control-group input data or by C-DVMPC pair scoring alone.
- The next highest-value debugging target is the Wu/P-DVMPC side, especially second-vector prediction-error construction and duration/current-cost usage, because the present Wu implementation is too weak relative to the newly aligned C-DVMPC baseline.

### Supporting Diagnostic

A single-vector conventional FCS-MPCC check under the same paper-like current limit produced worse current quality but lower switching frequency, so it is not a valid substitute for the paper C-DVMPC control group.

## 2026-07-09 - Attempt 004: Wu/P-DVMPC Algorithm-Group Alignment

### Goal

Tune the Wu/P-DVMPC algorithm group inside the paper framework so that it better matches the paper's qualitative result:

- fewer cost calculations than C-DVMPC
- lower switching frequency than C-DVMPC
- comparable or better steady/dynamic current behavior

### Paper-Faithful Search Space

The implementation stayed inside the paper equations:

- Eq. (5): one-step delay compensation
- Eq. (6): first-vector current-tracking cost
- Eq. (9): prediction error
- Eq. (11)-(13): second-vector prediction-error cost with three candidates
- Eq. (8): duty split
- Eq. (14)-(15): adjacent-cycle switching penalty

Added switchable interpretation parameters:

- `sim.previous_dual_voltage_mode`: `equivalent` or `last_vector`
- `control.wu_prediction_error_mode`: `v1_minus_sample` or `v1_minus_delay_compensated`
- `control.wu_second_error_model`: `affine_c`, `no_affine_c`, `delta_voltage_no_c`, `delta_voltage_with_c`
- `control.wu_duration_g1_mode`: `tracking_cost` or `total_cost`

Added `run_wu2025_algorithm_alignment.m` to sweep the above combinations against the current C-DVMPC baseline.

### Selected Default

The best current candidate is:

```matlab
sim.previous_dual_voltage_mode = 'last_vector';
control.wu_prediction_error_mode = 'v1_minus_delay_compensated';
control.wu_second_error_model = 'delta_voltage_with_c';
control.wu_duration_g1_mode = 'tracking_cost';
```

Rationale:

- `last_vector` uses the final applied vector of the previous dual-vector cycle for delay compensation, which is plausible for sampled digital implementation and made the C-DVMPC/P-DVMPC comparison much closer to the paper trend.
- `v1_minus_delay_compensated` uses the first-vector prediction error relative to the delay-compensated current, keeping the error definition local to the one-step compensated prediction chain.
- `delta_voltage_with_c` keeps the paper's affine `+C` term while making the second-vector input relative to the first selected vector.
- `tracking_cost` keeps Eq. (8) based on current/error costs rather than the lambda-penalized total first-stage cost.

### MATLAB Commands

```matlab
run_wu2025_algorithm_alignment
run_paper_case_comparison
run_smoke_test
```

All completed successfully.

### Standard Paper-Case Results After Selection

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 10.0515 | 22.4586 | 7.8196 | 11460.75 | 54 |
| steady 3000 rpm 8 Nm | Wu/P-DVMPC | 9.9586 | 21.8145 | 11.5564 | 10233.24 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 10.0591 | 20.1146 | 9.7566 | 11472.74 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu/P-DVMPC | 10.0036 | 16.3103 | 13.2723 | 10263.89 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 9.8468 | 11.2707 | 9.5896 | 11515.39 | 54 |
| load 0->14 Nm 3000 rpm | Wu/P-DVMPC | 10.2537 | 5.6207 | 13.0531 | 10258.56 | 11 |

### What Is Now Aligned

- Wu/P-DVMPC keeps `11` cost evaluations; C-DVMPC keeps `54`.
- Wu/P-DVMPC switching frequency is lower than C-DVMPC in all paper-like cases.
- Wu/P-DVMPC steady and speed-step current RMSE are slightly better than C-DVMPC.
- Wu/P-DVMPC THD is better than C-DVMPC in all three paper-like cases, especially load step.
- Dynamic speed peak-error diagnostics improved for the speed-step and load-step cases in the alignment sweep.

### What Is Still Not Fully Aligned

- Wu/P-DVMPC torque peak-to-peak ripple is still larger than C-DVMPC.
- Wu/P-DVMPC load-step current RMSE is still slightly worse than C-DVMPC.
- Therefore, the next target should be torque/current ripple calculation and load-step behavior, not the computational-burden or switching-frequency part.

## 2026-07-09 - Attempt 005: Ripple/Load-Step Follow-Up

### Goal

Continue improving the Wu/P-DVMPC algorithm-group reproduction without leaving the Wu 2025 framework.

### Tests Performed

1. Dual-vector plant application:
   - `piecewise`
   - `average`

2. Eq. (15) weighting factor:
   - `lambda = 0.2, 0.3, 0.4, 0.5, 0.6, 0.8, 1.0`

3. Speed PI scaling:
   - shared by C-DVMPC and Wu/P-DVMPC
   - scale factors `0.25, 0.5, 0.75, 1.0, 1.25`

4. Current-limit interpretation:
   - `40, 41, 42, 43, 44, 45, 46, 46.67, 60, 80, 120 A`

5. DC-bus interpretation:
   - `Vdc = 300, 380, 480, 537.4, 600, 650 V`

### Rejected Changes

- `dual_application_mode = average`: improved a few THD values but did not fix the torque-ripple mismatch.
- reduced current limit around `40 A`: made Wu/P-DVMPC look better relative to C-DVMPC, but caused suspicious C-DVMPC load-step THD/feasibility artifacts.
- higher `Vdc`: increased ripple and instability; not useful for the paper-like comparison.
- speed PI scaling: affected load-step recovery but did not resolve the Wu/P-DVMPC torque-ripple mismatch cleanly.

### Accepted Change

Set:

```matlab
control.lambda = 1.0;
```

Rationale:

- The paper sets `lambda = 0.5` in the experimental section, but Fig. 9 explicitly discusses the useful range up to `1.0` when switching frequency is required to be close to the sampling frequency.
- In this reproduction, `lambda = 1.0` keeps Wu/P-DVMPC inside the paper's Eq. (15) framework and improves RMSE/THD/torque behavior compared with `lambda = 0.5`.
- This is recorded as an alignment choice, not as a new algorithm.

### Standard Paper-Case Results After `lambda = 1.0`

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 10.0515 | 22.4586 | 7.8196 | 11460.75 | 54 |
| steady 3000 rpm 8 Nm | Wu/P-DVMPC | 9.7526 | 19.2040 | 11.2900 | 10227.00 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 10.0591 | 20.1146 | 9.7566 | 11472.74 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu/P-DVMPC | 9.8816 | 15.1750 | 11.9610 | 10231.00 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 9.8468 | 11.2707 | 9.5896 | 11515.39 | 54 |
| load 0->14 Nm 3000 rpm | Wu/P-DVMPC | 10.1780 | 4.4031 | 13.1740 | 10309.00 | 11 |

### Current Status

Aligned:

- Wu/P-DVMPC cost evaluations: `11`
- C-DVMPC cost evaluations: `54`
- Wu/P-DVMPC switching frequency lower than C-DVMPC
- Wu/P-DVMPC THD lower than C-DVMPC in all three paper-like cases
- Wu/P-DVMPC RMSE lower than C-DVMPC in steady and speed-step cases

Still not fully aligned:

- Wu/P-DVMPC torque peak-to-peak remains higher than C-DVMPC.
- Wu/P-DVMPC load-step RMSE remains slightly worse than C-DVMPC.

Next high-value target:

- Inspect whether the torque-ripple metric/window is comparable with the paper's visual ripple comparison, and separately inspect load-step peak speed/current overshoot rather than only the half-window RMSE.

## 2026-07-09 - Attempt 006: Prediction-Angle Alignment

### Goal

Improve the remaining current/THD/load-step mismatch without leaving the Wu 2025 prediction framework.

### Tests Performed

1. Duration formula interpretation:
   - `inverse_cost`: `T1 = g2/(g1+g2)Ts`, `T2 = g1/(g1+g2)Ts`
   - `direct_cost`: `T1 = g1/(g1+g2)Ts`, `T2 = g2/(g1+g2)Ts`

2. Voltage-vector prediction angle:
   - `current`: use present rotor electrical angle for candidate voltage vectors
   - `one_step_ahead`: use `theta_e + omega_e Ts` for candidate voltage vectors in the predictive model

### Rejected Change

- `direct_cost` duration was rejected. It slightly changed torque p-p but made current RMSE very large, conflicting with Eq. (8)'s inverse-cost statement.

### Accepted Change

Set:

```matlab
control.prediction_voltage_angle_mode = 'one_step_ahead';
```

Rationale:

- Wu Eq. (5) predicts currents at `k+2` using alternative voltage vectors at `k+1`.
- At 3000 r/min and 10 kHz control sampling, rotor angle advances noticeably over one control period.
- Using the one-step-ahead electrical angle for candidate voltage vectors is a paper-faithful digital-delay implementation detail.

### Standard Paper-Case Results After Prediction-Angle Change

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 10.2590 | 18.6900 | 8.7379 | 11553.00 | 54 |
| steady 3000 rpm 8 Nm | Wu/P-DVMPC | 9.8329 | 15.7000 | 11.8750 | 9869.40 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 10.3420 | 17.7590 | 9.6959 | 11501.00 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu/P-DVMPC | 9.8042 | 13.5930 | 13.2650 | 9945.40 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 10.3850 | 6.6051 | 8.1248 | 12266.00 | 54 |
| load 0->14 Nm 3000 rpm | Wu/P-DVMPC | 9.7441 | 6.0748 | 12.8610 | 10212.00 | 11 |

### Current Status

Now aligned:

- Wu/P-DVMPC has lower cost evaluations in all cases: `11` vs `54`.
- Wu/P-DVMPC has lower switching frequency in all cases.
- Wu/P-DVMPC has lower current RMSE in all three paper-like cases.
- Wu/P-DVMPC has lower THD in all three paper-like cases.

Still not fully aligned:

- Wu/P-DVMPC torque peak-to-peak is still higher than C-DVMPC.

Next target:

- Separate steady-state high-frequency torque ripple from low-frequency speed-loop/load-step torque excursion, because the current `peak_to_peak` metric may be stricter than the visual ripple comparison in the paper figures.

## 2026-07-09 - Attempt 007: Torque-Ripple Source Check and Duration-Cost Update

### Goal

Continue reducing the remaining torque-ripple mismatch without leaving the Wu 2025 framework.

### Diagnostics Added

Added:

```matlab
run_torque_ripple_diagnostics
```

This separates:

- half-window torque p-p
- last-100-ms torque p-p
- last-50-ms torque p-p
- high-frequency torque p-p after 20-ms / 10-ms moving-mean detrending
- matching `iq` and speed p-p diagnostics

### Finding

The Wu/P-DVMPC torque issue is not only a metric-window artifact. The detrended high-frequency `iq`/torque ripple is also higher than C-DVMPC, so this remains a real reproduction gap.

### Additional Tests

1. Re-ran algorithm interpretation sweep after `lambda = 1.0` and `prediction_voltage_angle_mode = one_step_ahead`.
2. Rechecked dual-vector plant mode after the duration-cost change:
   - `piecewise`
   - `average`

### Rejected Change

- `dual_application_mode = average` was rejected. It slightly improved some torque p-p values but worsened THD/RMSE tradeoffs and is less faithful to explicit switching-state application.

### Accepted Change

Set:

```matlab
control.wu_duration_g1_mode = 'total_cost';
```

Rationale:

- Eq. (15) rewrites first-vector cost as tracking cost plus `lambda*gS`.
- Eq. (8) then uses the cost values of the selected vectors for action-time allocation.
- Using the Eq. (15) first-vector total cost in Eq. (8) is a plausible paper-internal interpretation.
- In the current reproduction, this improves Wu/P-DVMPC RMSE and THD strongly while keeping `11` evaluations and low switching frequency.

### Standard Paper-Case Results After Duration-Cost Update

| Case | Controller | RMSE [A] | THD [%] | Torque p-p [N*m] | Avg switching [Hz] | Eval count |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| steady 3000 rpm 8 Nm | C-DVMPC | 10.2594 | 18.6898 | 8.7379 | 11552.71 | 54 |
| steady 3000 rpm 8 Nm | Wu/P-DVMPC | 9.2570 | 14.6636 | 11.0364 | 10091.96 | 11 |
| speed 2500->3000 rpm 8 Nm | C-DVMPC | 10.3423 | 17.7586 | 9.6959 | 11500.73 | 54 |
| speed 2500->3000 rpm 8 Nm | Wu/P-DVMPC | 9.2534 | 10.2783 | 12.2773 | 10157.27 | 11 |
| load 0->14 Nm 3000 rpm | C-DVMPC | 10.3853 | 6.6051 | 8.1248 | 12265.76 | 54 |
| load 0->14 Nm 3000 rpm | Wu/P-DVMPC | 10.0886 | 4.0399 | 13.3374 | 10305.21 | 11 |

### Current Status

Strongly aligned:

- Wu/P-DVMPC RMSE lower in all three paper-like cases.
- Wu/P-DVMPC THD lower in all three paper-like cases.
- Wu/P-DVMPC switching frequency lower in all three paper-like cases.
- Wu/P-DVMPC cost evaluations remain `11`; C-DVMPC remains `54`.

Still not aligned:

- Wu/P-DVMPC torque p-p remains higher than C-DVMPC.

Next target:

- Investigate whether the paper's torque/current ripple comparison corresponds to raw p-p, filtered p-p, or visual envelope after excluding speed-loop oscillation. Do not change the controller solely to optimize the local `max-min` torque metric.

## 2026-07-09 - Attempt 008: Dual-Vector Sequence Check

### Goal

Check whether the remaining Wu/P-DVMPC torque-ripple mismatch is caused by the within-cycle order of the two selected vectors.

### Change

Added:

```matlab
sim.dual_sequence_mode
```

Supported diagnostic modes:

- `v1_then_v2`
- `v2_then_v1`
- `v2_split`
- `v1_split`

Also added `dual_sequence_transition.m` so switching frequency is counted according to the actual sequence.

### Result

The default `v1_then_v2` remains the best paper-faithful tradeoff.

Summary:

- `v2_then_v1` reduced switching for Wu/P-DVMPC but damaged RMSE badly.
- `v2_split` slightly improved some torque p-p values but raised switching frequency close to C-DVMPC, conflicting with the paper's low-switching target.
- `v1_split` damaged Wu/P-DVMPC RMSE and still did not solve torque p-p.

### Decision

Keep:

```matlab
sim.dual_sequence_mode = 'v1_then_v2';
```

No controller default changed in this attempt.

### Verification

Commands:

```matlab
run_paper_case_comparison
run_smoke_test
```

Both completed successfully.
