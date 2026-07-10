# Strict Smoke Status

日期：2026-07-09

## 结论

smoke 工况下，Wu/P-DVMPC 算法组已经通过本项目定义的严格代理复现判据。

这次判断只看算法组自身的绝对效果，不以“优于 C-DVMPC 对照组”为成功依据。

## 最终配置

关键配置：

```matlab
% config/inverter_params.m
inverter.Vdc = 40;

% config/control_params.m
control.lambda = 0.5;
control.speed_kp = 1.2;
control.speed_ki = 380.0;
control.wu_prediction_error_mode = 'v1_minus_sample';
control.wu_first_selection_mode = 'total_cost';
control.wu_second_error_model = 'delta_voltage_no_c';
control.wu_duration_g1_mode = 'tracking_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.prediction_voltage_angle_mode = 'one_step_ahead';
control.wu_delay_compensation_mode = 'ignored';
```

## 验证命令

```matlab
initialize_paths;
run_strict_smoke_wu;
```

## 最终结果

结果文件：

```text
results/strict_smoke/wu2025_strict_smoke_metrics.csv
```

| Metric | Value |
|---|---:|
| speed_pp_rpm | 2.2530 |
| id_pp_A | 2.7815 |
| iq_pp_A | 2.1139 |
| torque_pp_Nm | 0.7610 |
| speed_mean_error_rpm | 0.6907 |
| iq_mean_error_A | 0.7540 |
| switching_frequency_Hz | 9244.4 |
| mean_total_eval_count | 11 |
| overall | pass |

## 重要限制

这是 smoke 阶段结果，不是 Wu 论文正式三工况或全工况的最终复现。

`Vdc=40 V` 是为了 smoke 算法组绝对效果闭环得到的代理标定值。论文实验中 `UDC` 的具体复现取值仍需在正式工况阶段重新校核，不能直接把 smoke 配置推广为论文最终配置。
