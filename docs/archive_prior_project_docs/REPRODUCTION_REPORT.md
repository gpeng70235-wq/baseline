# Reproduction Report

## 1. Paper Algorithm Flow

The implementation follows the flow documented in `paper_algorithm_analysis.md`:
sample currents, transform to dq, run the shared speed PI loop, perform current
prediction and one-step delay compensation, select V1 from eight voltage
vectors, generate three V2 candidates by one-leg switching changes, select V2 by
prediction-error cost, compute vector durations, evaluate switching activity,
and apply the selected vector(s) to the common PMSM plant.

## 2. Formula to Code Mapping

- Eq. (1)-(2): `common/voltage_vector_table.m`,
  `common/switching_state_table.m`
- Eq. (3)-(5): `common/pmsm_discrete_matrices.m`,
  `common/predict_current_dq.m`, `plant/ipmsm_model.m`
- Eq. (6): `controllers/conventional_fcs_mpcc/cost_function.m`,
  `controllers/wu2025_dv_mpcc/select_first_vector.m`
- Eq. (7): `controllers/wu2025_dv_mpcc/wu2025_controller.m`
- Eq. (8): `controllers/wu2025_dv_mpcc/compute_vector_duration.m`
- Eq. (9)-(13): `generate_second_candidates.m`,
  `select_second_vector.m`
- Eq. (14)-(15): `compute_switching_cost.m`,
  `select_first_vector.m`

## 3. Project Structure

The project separates `plant`, `controllers`, `common`, `analysis`,
`validation`, `plots`, `config`, and `results`. Conventional FCS-MPCC and Wu
2025 DV-MPCC are implemented in separate controller folders.

## 4. Conventional Baseline Results

MATLAB R2024b validation was run with:

```matlab
run_all_cases
```

The conventional single-vector FCS-MPCC baseline completed all four initial
cases without NaN/Inf, illegal vector indices, or cost-evaluation-count errors.
The generated metrics are saved in `results/conventional/<case>/metrics.csv`.

| Case | Current RMSE [A] | THD [%] | Torque p-p [N*m] | Avg. leg switching [Hz] | Mean eval count |
| --- | ---: | ---: | ---: | ---: | ---: |
| smoke | 12.6471 | NaN | 9.4333 | 9912.28 | 8 |
| nominal_steady_state | 12.0877 | 185.2506 | 13.1654 | 9010.81 | 8 |
| speed_step | 11.8477 | 131.7097 | 14.3771 | 8944.31 | 8 |
| load_torque_step | 11.9942 | 149.3632 | 11.9077 | 9068.99 | 8 |

## 5. Wu 2025 Results

Wu-specific logs include V1 index, V2 index, the three-candidate set, d1/d2,
T1/T2, switching transitions, first-stage costs, second-stage costs, and total
cost in `results/wu2025/<case>/timeseries.mat`.

The Wu 2025 DV-MPCC chain completed all four cases with exactly 8 first-stage
and 3 second-stage cost evaluations per control period.

| Case | Current RMSE [A] | THD [%] | Torque p-p [N*m] | Avg. leg switching [Hz] | Mean eval count |
| --- | ---: | ---: | ---: | ---: | ---: |
| smoke | 6.2745 | NaN | 6.1271 | 9254.39 | 11 |
| nominal_steady_state | 6.3510 | 191.0779 | 8.1930 | 8844.56 | 11 |
| speed_step | 6.8037 | 144.0961 | 13.1847 | 8935.99 | 11 |
| load_torque_step | 6.7016 | 125.6225 | 9.9961 | 8960.93 | 11 |

## 6. Controller Comparison

Comparison CSV files are generated under `results/tables/` after running both
controllers for a case. Metrics include current RMSE, current THD, torque ripple,
switching frequency, and execution time.

| Case | Delta RMSE [A] | Delta THD [%] | Delta torque p-p [N*m] | Delta avg. leg switching [Hz] | Delta mean time [s] |
| --- | ---: | ---: | ---: | ---: | ---: |
| smoke | -6.3726 | NaN | -3.3063 | -657.89 | 8.05e-05 |
| nominal_steady_state | -5.7367 | 5.8272 | -4.9725 | -166.25 | 7.69e-05 |
| speed_step | -5.0439 | 12.3864 | -1.1924 | -8.31 | 7.27e-05 |
| load_torque_step | -5.2925 | -23.7407 | -1.9115 | -108.06 | 6.91e-05 |

## 7. Trends Consistent With the Paper

The implemented Wu controller reproduces the key algorithmic burden claim:
8 first-vector evaluations plus 3 second-vector evaluations, for 11 cost
evaluations per period. The requested conventional single-vector baseline uses 8
evaluations, so this project does not compare against the paper's conventional
DV-MPC 54-evaluation method or the reduced 24-evaluation method from [26].

In the current simplified simulation, Wu 2025 also shows lower current RMSE,
lower torque peak-to-peak ripple, and lower average leg switching activity than
the single-vector baseline across the four initial cases.

## 8. Differences From the Paper

Current known differences are engineering assumptions: speed PI gains, viscous
damping, DC-link voltage interpretation, prior dual-vector voltage used for
delay compensation, THD window, and switching-frequency definition. These are
listed in `implementation_assumptions.md` and `paper_ambiguities.md`.

The THD results are not yet a high-confidence reproduction of the paper figures.
The nominal and speed-step cases show higher Wu THD than the single-vector
baseline in this simplified setup, while the load-torque-step case shows lower
Wu THD. Possible causes are the short simulation windows, simplified inverter and
plant assumptions, the FFT window approximation, the speed PI assumptions, and
the fact that the comparison baseline here is the user-requested single-vector
FCS-MPCC rather than the paper's C-DVMPC/R-DVMPC baselines.

## 9. Engineering Implementation Assumptions

See `implementation_assumptions.md`.

## 10. Current Reproduction Confidence

PARTIAL_REPRODUCTION

The algorithm chain, independent plant, validation hooks, result saving, and the
four requested initial cases are implemented and have executed successfully in
MATLAB R2024b. Confidence remains partial because several paper details require
engineering assumptions and because the THD trend is not consistently aligned
with the paper figures.
