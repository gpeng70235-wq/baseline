# Strict Full-Case Extension Log

项目：`Wu2025_PDVMPC_StrictFullCases_Rebuild_20260709`

目标：从 smoke 已通过的 Wu/P-DVMPC 算法组配置出发，尝试扩展到基础全工况和论文式三工况。

## 判据

本阶段仍然只判断 Wu/P-DVMPC 算法组自身，不以“优于对照组”为成功依据。

核心硬约束：

- 每周期 cost evaluation count 必须为 11。
- 平均开关频率尽量接近 10 kHz，当前代理窗口为 8-12 kHz。
- 仿真不得出现 NaN/Inf、非法矢量、失稳。
- 速度、电流、转矩波动必须处于合理量级。

脚本：

```matlab
initialize_paths;
run_strict_full_wu;
```

输出：

```text
results/strict_full/wu2025_strict_full_metrics.csv
```

## Attempt 001 - Smoke Defaults Applied to Full Cases

起点来自 strict smoke 通过配置：

- `Vdc = 40 V`
- `lambda = 0.5`
- `speed_kp = 1.2`
- `speed_ki = 380`
- `wu_delay_compensation_mode = ignored`
- `wu_second_error_model = delta_voltage_no_c`
- `wu_duration_g1_mode = tracking_cost`
- `prediction_voltage_angle_mode = one_step_ahead`

结果：

- smoke 通过。
- 其余基础工况和论文式工况均未通过稳定/跟踪判据。
- 主要问题是 `Vdc=40 V` 在更高速度和更大负载下电压裕度不足：
  - `nominal_steady_state` 平均速度误差约 1010.6 rpm。
  - `paper_steady_3000rpm_8Nm` 平均速度误差约 3000.8 rpm。
  - 论文式 3000 rpm 工况基本无法跟踪目标速度。

结论：

- smoke 阶段得到的低母线代理配置不能直接扩展到全工况。
- 进入全工况必须重新校核 `Vdc` 和论文未给出的速度 PI 假设。

## Attempt 002 - Full-Case Vdc / Speed PI Sweep

计划：

- 新增全工况参数 sweep。
- 保持 Wu/P-DVMPC 结构、`lambda=0.5`、11 次评价、忽略数字延时等 smoke 阶段论文解释。
- 扫描 `Vdc` 和速度 PI，寻找能覆盖基础工况和论文式三工况的折中配置。

结果：

- sweep 没有找到通过全部工况严格判据的固定参数组合。
- 最好折中组合：`Vdc=300 V`, `speed_kp=1.2`, `speed_ki=120`。
- 该组合评价次数全部为 11，速度误差显著改善，平均开关频率约 8.62 kHz。
- 但所有组合在稳定/纹波判据上仍未整体通过，主要问题是高 Vdc 下电流/转矩纹波偏大。

## Attempt 003 - Promote Best Full-Case Tracking Compromise

修改：

- `config/inverter_params.m`: `Vdc = 300`。
- `config/control_params.m`: `speed_kp = 1.2`, `speed_ki = 120`。

理由：

- `Vdc=40 V` 是 smoke 代理配置，不能覆盖 1000/3000 rpm 工况。
- `Vdc=300 V` 在 sweep 中给出最好的全工况速度跟踪折中。

结果：待运行详细全工况验证。

详细结果：

- 评价次数：全部 11。
- 论文式三工况速度误差：约 3.55-3.91 rpm，速度跟踪已经可用。
- 论文式三工况 THD：约 4.30%-8.25%，比低电压 smoke 配置明显合理。
- 主要失败项：电流峰峰值约 20-23 A，转矩峰峰值约 7.3-8.4 N*m，纹波过大。

## Attempt 004 - Synthetic Dual-Vector Application for Full Cases

修改：

- `config/simulation_params.m`: `dual_application_mode = 'average'`。

理由：

- 论文公式 (7) 描述最终合成电压矢量，实验波形通常体现控制效果而非 10 us 开关纹波细节。
- 在全工况阶段先验证合成矢量解释是否能降低电流/转矩峰峰值。

结果：待运行。

结果：

- 平均合成矢量作用没有根本降低纹波。
- 论文式三工况速度误差仍较小，但电流/转矩峰峰值仍偏大。

## Attempt 005 - Full-Case Algorithm Interpretation Sweep

计划：

- 固定 `Vdc=300 V`, `speed_kp=1.2`, `speed_ki=120`。
- 扫描论文内算法解释项：
  - 是否忽略延时；
  - 第二矢量误差模型；
  - `g1` 用 tracking cost 或 total cost；
  - 电压角度预测；
  - piecewise 或 average 合成矢量作用。

结果：

- sweep 没有找到全工况通过严格判据的算法解释组合。
- 最好组合仍接近当前默认配置：
  - `delay_mode = ignored`
  - `error_model = delta_voltage_no_c`
  - `duration_g1_mode = tracking_cost`
  - `angle_mode = one_step_ahead`
  - `application_mode = average`
- 最好组合 summary：
  - 评价次数：7/7 工况通过。
  - 开关频率：6/7 工况在 8-12 kHz 代理范围内。
  - 稳定/纹波严格判据：0/7 工况通过。
  - 最大速度平均误差：约 5.69 rpm。
  - 最大转矩峰峰值：约 8.24 N*m。
  - 最大 iq 峰峰值：约 22.88 A。

结论：

- 从 smoke 扩展到全工况后，速度跟踪和 11 次评价可以保持。
- 当前主要瓶颈是全工况下电流/转矩纹波偏大，尚未达到严格算法组复现效果。
- 继续优化应集中在论文式 (9)-(13) 的第二矢量误差预测、公式 (8) 的占空比分配，以及 `UDC`/电压标定，而不是再用“优于对照组”作为成功标准。

## Control-Group Check

补跑：

```matlab
initialize_paths;
run_all_cases;
run_paper_case_comparison;
```

结论：

- C-DVMPC cost evaluation count 为 54，结构上符合论文传统 DV-MPC 对照组。
- C-DVMPC 平均开关频率总体高于 Wu/P-DVMPC，方向上符合论文。
- 但当前 C-DVMPC 在论文式三工况中的 RMSE、THD、转矩峰峰值都明显优于 Wu/P-DVMPC，说明对照组性能偏强，不能说已经和论文对照组完全一致。

论文式三工况 C-DVMPC：

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval |
|---|---:|---:|---:|---:|---:|
| paper steady 3000 rpm 8 Nm | 5.1463 | 5.9034 | 4.2873 | 10205.3 | 54 |
| paper speed step 2500->3000 rpm 8 Nm | 5.2162 | 5.6205 | 3.9518 | 10048.0 | 54 |
| paper load step 0->14 Nm 3000 rpm | 5.6714 | 3.2005 | 2.9309 | 10036.0 | 54 |
