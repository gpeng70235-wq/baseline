# Paper Algorithm Iteration Status

日期：2026-07-09

当前阶段：已完成多轮全工况算法组迭代。

## 当前结论

当前版本已经把 Wu/P-DVMPC 算法组在论文式三工况上的效果推进到“近似可用”状态，但还不能宣称完全高保真复现。

已经达到：

- 论文式三工况全部保持 11 次 cost evaluation。
- 论文式三工况速度误差较小。
- 论文式三工况 RMSE 约 3.04-3.26 A。
- 论文式三工况 THD 约 4.94%-6.43%。
- 论文式三工况转矩峰峰值约 3.23-3.61 N*m。
- 论文式三工况 dq 电流峰峰值约 9-10 A。

尚未完全达到：

- 平均开关频率约 7.7-7.9 kHz，低于 10 kHz 采样频率。
- 基础 speed_step 工况仍有明显速度波动。
- dq 电流峰峰值仍高于论文图中 P-DVMPC 几乎无振动的视觉效果。

## 当前默认配置

```matlab
inverter.Vdc = 180;
control.lambda = 0.5;
control.speed_kp = 0.8;
control.speed_ki = 120.0;
control.wu_first_selection_mode = 'total_cost';
control.wu_delay_compensation_mode = 'ignored';
control.wu_second_error_model = 'delta_voltage_with_c';
control.wu_duration_g1_mode = 'total_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.wu_duration_g2_scale = 8.0;
control.prediction_voltage_angle_mode = 'one_step_ahead';
sim.dual_application_mode = 'average';
```

## Final Paper-Like Case Metrics

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval |
|---|---:|---:|---:|---:|---:|
| steady 3000 rpm / 8 Nm | 3.0458 | 4.9411 | 3.5089 | 7864.9 | 11 |
| speed step 2500->3000 rpm / 8 Nm | 3.0421 | 6.1701 | 3.6082 | 7874.2 | 11 |
| load step 0->14 Nm / 3000 rpm | 3.2596 | 6.4329 | 3.2280 | 7708.9 | 11 |

## Key Files

```text
results/strict_full/wu2025_strict_full_metrics.csv
results/paper_algo_iter/paper_algo_formula_sweep.csv
results/paper_algo_iter/paper_algo_vdc_pi_sweep.csv
results/paper_algo_iter/paper_algo_duration_scale_sweep.csv
results/paper_algo_iter/paper_algo_lambda_sweep.csv
```
