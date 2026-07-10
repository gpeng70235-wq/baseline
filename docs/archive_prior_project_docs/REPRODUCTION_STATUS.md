# Reproduction Status

整理日期：2026-07-09

## 版本定位

本项目是 Wu 2025 P-DVMPC 论文复现的“主趋势阶段版本”。代码从调试工程 `Wu2025_C_DVMPC_Reproduction` 收拢而来，目标是提供一个结构清楚、可直接运行、便于后续 AI 或人工继续修改的项目。

本版本不声称已经完全逐点复现论文算法组。严格标准应是 Wu/P-DVMPC 算法组自身接近论文中的 P-DVMPC 绝对效果，而不是只要优于本项目 C-DVMPC 对照组。

## 当前核心结果

标准入口：

```matlab
initialize_paths;
run_all_cases;
run_paper_case_comparison;
```

其中 `run_smoke_test` 只用于快速检查仿真链路，不作为最终复现结论依据。`run_all_cases` 覆盖当前配置的完整基础工况，`run_paper_case_comparison` 用于论文式三工况对比。

标准结果文件：

```text
results/tables/paper_case_c_dvmpc_wu_metrics.csv
```

最近一次基准结果如下。

| Case | Controller | Current RMSE | Current THD | Torque p-p | Switching freq | Cost evals |
|---|---|---:|---:|---:|---:|---:|
| steady_3000rpm_8Nm | C-DVMPC | 10.2594 | 18.6898 | 8.7379 | 11552.7 | 54 |
| steady_3000rpm_8Nm | Wu/P-DVMPC | 9.2570 | 14.6636 | 11.0364 | 10092.0 | 11 |
| speed_step_2500_3000rpm_8Nm | C-DVMPC | 10.3423 | 17.7586 | 9.6959 | 11500.7 | 54 |
| speed_step_2500_3000rpm_8Nm | Wu/P-DVMPC | 9.2534 | 10.2783 | 12.2773 | 10157.3 | 11 |
| load_step_0_14Nm_3000rpm | C-DVMPC | 10.3853 | 6.6051 | 8.1248 | 12265.8 | 54 |
| load_step_0_14Nm_3000rpm | Wu/P-DVMPC | 10.0886 | 4.0399 | 13.3374 | 10305.2 | 11 |

## 已达标部分

- 算法复杂度趋势达标：Wu/P-DVMPC 为 11 次评价，C-DVMPC 为 54 次评价。
- 平均开关频率趋势达标：三个论文式工况中 Wu/P-DVMPC 均低于 C-DVMPC。
- 电流 RMSE 趋势达标：三个论文式工况中 Wu/P-DVMPC 均低于 C-DVMPC。
- 电流 THD 趋势达标：三个论文式工况中 Wu/P-DVMPC 均低于 C-DVMPC。
- 工程结构已隔离：本目录不依赖旧调试项目运行。

## 未完全达标部分

- 严格论文复现判据尚未达标。当前结论主要来自相对趋势，不是论文算法组绝对波形/量级对齐。
- 当前默认 `control.lambda = 1.0`，而论文实验段明确采用 `lambda = 0.5`。
- 转矩峰峰值尚未对齐论文趋势：当前 Wu/P-DVMPC 转矩峰峰值仍高于 C-DVMPC。
- 已通过 `diagnostics/run_highres_torque_diagnostics.m` 做过 10 us 高分辨率诊断，结论是该问题不是简单指标窗口或采样分辨率造成的。

## 当前 Wu/P-DVMPC 配置

位于 `config/control_params.m`：

```matlab
control.lambda = 1.0;
control.c_dvmpc_selection_mode = 'sum_individual_costs';
control.c_dvmpc_order_mode = 'enumerated';
control.wu_prediction_error_mode = 'v1_minus_delay_compensated';
control.wu_first_selection_mode = 'total_cost';
control.wu_second_error_model = 'delta_voltage_with_c';
control.wu_duration_g1_mode = 'total_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.prediction_voltage_angle_mode = 'one_step_ahead';
```

位于 `config/simulation_params.m`：

```matlab
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_then_v2';
sim.previous_dual_voltage_mode = 'last_vector';
```

## 后续优先方向

如果继续追求“完全高保真”，优先检查以下位置：

1. `controllers/wu2025_dv_mpcc/compute_vector_duration.m`
2. `controllers/wu2025_dv_mpcc/select_second_vector.m`
3. `controllers/wu2025_dv_mpcc/apply_dual_vector.m`
4. `common/dual_sequence_transition.m`

重点仍应围绕论文式 (9)-(13) 的预测误差、第二矢量选择、持续时间分配和双矢量作用顺序，不建议偏离为任意经验调参。
