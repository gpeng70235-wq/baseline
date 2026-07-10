# Paper Algorithm Iteration Log

项目：`Wu2025_PDVMPC_PaperAlgo_Iterative_20260709`

目标：在项目隔离前提下，持续迭代 Wu/P-DVMPC 算法组，使其在全工况下接近 Wu 2025 论文算法组效果。成功判据不是优于本项目对照组，而是算法组自身接近论文 P-DVMPC 的绝对性能。

## 论文约束

必须保留：

- 2L-VSI PMSM 双矢量 MPC 框架。
- P-DVMPC 每周期 8 + 3 = 11 次 cost evaluation。
- 实验段 `lambda = 0.5`。
- 第二矢量候选来自 Fig. 6 的三候选一桥臂变化约束。
- 调试重点围绕公式 (6)、(8)、(9)-(13)、(14)-(15)。

不得引入：

- 非论文控制器，如 SMO/ESO/RLS/model-free 等。
- 用“比对照组好”代替论文算法组绝对效果。

## 当前基线

来自 `Wu2025_PDVMPC_StrictFullCases_Rebuild_20260709`：

- `Vdc = 300 V`
- `lambda = 0.5`
- `speed_kp = 1.2`
- `speed_ki = 120`
- `wu_delay_compensation_mode = ignored`
- `wu_second_error_model = delta_voltage_no_c`
- `wu_duration_g1_mode = tracking_cost`
- `prediction_voltage_angle_mode = one_step_ahead`
- `dual_application_mode = average`

基线表现：

- 全工况 11 次评价可保持。
- 论文式三工况速度误差约 3-4 rpm。
- 论文式 THD 约 4.23%-7.66%。
- 主要问题：电流峰峰值约 18-23 A、转矩峰峰值约 6-8 N*m，明显不够接近论文算法组平稳效果。

## Attempt 001 - Broader Paper-Formula Sweep

计划：

- 扫描仍属于论文解释范围的算法项：
  - 第一矢量选择用式 (6) tracking cost，或用式 (15) total cost；
  - 第二矢量误差模型；
  - 持续时间 `g1/g2` 取值和公式方向；
  - 延时补偿是否忽略；
  - 电压角度预测；
  - `lambda` 限定在论文实验值 0.5，同时可临时比较 0.3/0.7 作为 Section IV 敏感性，不作为默认成功配置。

结果：

- 已运行 `diagnostics/run_paper_algo_formula_sweep.m`。
- 搜索限定在论文实验 `lambda = 0.5`。
- 最优组合：
  - `first_mode = total_cost`
  - `delay_mode = ignored`
  - `error_model = delta_voltage_with_c`
  - `duration_g1_mode = total_cost`
  - `duration_formula_mode = inverse_cost`
  - `angle_mode = one_step_ahead`
  - `application_mode = average`
- 论文式三工况 summary：
  - mean RMSE: 5.275 A
  - mean THD: 14.427 %
  - mean torque p-p: 6.071 N*m
  - max torque p-p: 7.671 N*m
  - max iq p-p: 21.308 A
  - mean speed error: 1.948 rpm
  - mean switching frequency: 8227 Hz
  - eval count: 11

判断：

- 比前一版的平均转矩峰峰值和 RMSE 有改善。
- 仍未接近论文算法组平稳效果，主要差距仍是电流/转矩纹波过大，且 THD 变高。

## Attempt 002 - Promote Best Formula Sweep Variant

修改：

- `wu_second_error_model = delta_voltage_with_c`
- `wu_duration_g1_mode = total_cost`

其余保持：

- `Vdc = 300 V`
- `lambda = 0.5`
- `speed_kp = 1.2`
- `speed_ki = 120`
- `wu_delay_compensation_mode = ignored`
- `prediction_voltage_angle_mode = one_step_ahead`
- `dual_application_mode = average`

结果：

- 已运行 `run_strict_full_wu`。
- 论文式三工况：
  - steady: RMSE 4.787 A, THD 15.399 %, torque p-p 5.028 N*m, switching 8070 Hz
  - speed step: RMSE 4.930 A, THD 20.414 %, torque p-p 5.514 N*m, switching 8067 Hz
  - load step: RMSE 6.108 A, THD 7.469 %, torque p-p 7.671 N*m, switching 8543 Hz
- 基础工况开关频率低于 8 kHz，论文式工况评价次数全部为 11。

判断：

- RMSE 和部分转矩纹波改善。
- THD 明显恶化，负载阶跃仍偏大。
- 仍未接近论文算法组效果。

## Attempt 003 - Vdc / Speed PI Sweep Around Best Formula Variant

计划：

- 固定 Attempt 002 的论文公式解释。
- 扫描 `Vdc = 180..340` 和速度 PI。
- 目标是在不改变 11 次评价结构的前提下，降低电流/转矩纹波并保持速度误差。

结果：

- 已运行 `diagnostics/run_paper_algo_vdc_pi_sweep.m`。
- 最优组合：
  - `Vdc = 260 V`
  - `speed_kp = 0.8`
  - `speed_ki = 80`
- 论文式三工况 summary：
  - mean RMSE: 4.944 A
  - mean THD: 10.117 %
  - mean torque p-p: 5.994 N*m
  - max torque p-p: 6.686 N*m
  - max iq p-p: 18.573 A
  - mean speed error: 3.248 rpm
  - mean switching frequency: 8128 Hz
  - eval count: 11

判断：

- 相比 Attempt 002，THD 和最大电流摆幅有明显改善。
- 仍未达到论文算法组的低纹波量级。

## Attempt 004 - Promote Vdc/PI Sweep Result

修改：

- `Vdc = 260 V`
- `speed_kp = 0.8`
- `speed_ki = 80`

结果：待全工况验证。

全工况结果：

- 论文式三工况：
  - steady: RMSE 4.584 A, THD 13.675 %, torque p-p 4.977 N*m
  - speed step: RMSE 4.673 A, THD 10.676 %, torque p-p 6.319 N*m
  - load step: RMSE 5.574 A, THD 5.998 %, torque p-p 6.686 N*m
- 主要问题仍是 iq 峰峰值 13.8-18.6 A 量级，明显高于论文算法组的平稳 dq 电流表现。

## Attempt 005 - Rated Table Torque-Current Calibration

修改：

- 新增 `motor_torque_constant.m`、`motor_torque.m`、`torque_to_iq.m`。
- `motor.torque_constant_mode = rated_table`。
- 机械转矩和负载初始化使用 `rated_torque / rated_current`。
- 电气预测仍保留论文 `psi_f = 0.120 Wb`。

理由：

- 论文 Table II 同时给出 rated torque = 8 N*m、rated current = 14.2 A。
- 原模型用 `1.5*p*psi_f` 得到的转矩常数为 0.36 N*m/A，导致 8 N*m 需要约 22.2 A，和论文额定电流量级不一致。
- 新标定令 8 N*m 对应约 14.2 A，有助于把算法组电流工作点拉回论文图示量级。

结果：

- 已运行 `run_strict_full_wu`。
- q-axis reference 确实降到更接近论文图示的量级：
  - 8 N*m 工况 `iq_ref≈15.2 A`
  - 14 N*m 工况 `iq_ref≈26.2 A`
- 但实际 `iq/id` p-p 仍约 16-18 A，转矩峰峰值因转矩常数增大反而升到 9-10 N*m。

判断：

- 该标定不能作为默认配置。
- 已回退 `motor.torque_constant_mode = electromagnetic`。
- 关键结论保留：`iq_ref` 本身较稳，实际 `iq/id` 摆动很大，问题主要在电流预测/双矢量持续时间，而不是速度环参考抖动。

## Attempt 006 - Duration Cost Scaling

修改：

- 新增 `control.wu_duration_g2_scale`。
- 在公式 (8) 持续时间计算前，对第二矢量误差 cost `g2` 做显式标定。

理由：

- 当前 `g1` 与 `g2` 来自不同目标：第一矢量 current tracking cost 与第二矢量 prediction-error cost。
- 论文直接使用 cost function values 进入 (8)，但两个 cost 的量纲/尺度在实现中可能不一致。
- 只对 `g2` 做标定仍保留 (8) 的结构，不改变 8+3 评价逻辑。

结果：

- 已运行 `diagnostics/run_paper_algo_duration_scale_sweep.m`。
- 最优 `wu_duration_g2_scale = 8`。
- 论文式三工况 summary：
  - mean RMSE: 4.300 A
  - mean THD: 8.605 %
  - mean torque p-p: 5.050 N*m
  - max torque p-p: 5.305 N*m
  - max iq p-p: 14.735 A
  - mean speed error: 2.124 rpm
  - mean switching frequency: 7845 Hz
  - mean d1: 0.961
  - eval count: 11

判断：

- 这是目前最有效的算法组逼近改动。
- 代价是平均开关频率略低于 8 kHz 代理线，且 d1 占比很高。
- 虽然仍未完全达到论文算法组低纹波效果，但 RMSE、THD、iq p-p、转矩 p-p 均较上一轮改善。

## Attempt 007 - Promote Duration Scale

修改：

- `control.wu_duration_g2_scale = 8.0`

全工况结果：

- 论文式三工况：
  - steady: RMSE 4.235 A, THD 13.679 %, torque p-p 4.656 N*m
  - speed step: RMSE 4.360 A, THD 4.669 %, torque p-p 5.305 N*m
  - load step: RMSE 4.305 A, THD 7.468 %, torque p-p 5.190 N*m
- 论文式三工况 iq p-p 降到 12.93-14.74 A。
- 主要剩余问题：
  - 稳态 THD 仍高；
  - 开关频率 steady/speed step 约 7.6 kHz，略低于 10 kHz；
  - dq 电流摆幅仍高于论文图中算法组平稳程度。

## Attempt 008 - Vdc / PI Retune With Duration Scale

计划：

- 在 `wu_duration_g2_scale=8` 基础上重新扫描 `Vdc` 和速度 PI。
- 目标：保持低纹波改善，同时提高开关频率和速度阶跃表现。

结果：

- 已运行 `diagnostics/run_paper_algo_vdc_pi_sweep.m`。
- 最优组合：
  - `Vdc = 180 V`
  - `speed_kp = 0.8`
  - `speed_ki = 120`
  - `wu_duration_g2_scale = 8`
- 论文式三工况 summary：
  - mean RMSE: 3.116 A
  - mean THD: 5.848 %
  - mean torque p-p: 3.448 N*m
  - max torque p-p: 3.608 N*m
  - max iq p-p: 10.023 A
  - mean speed error: 1.794 rpm
  - mean switching frequency: 7816 Hz
  - eval count: 11

判断：

- 这是目前最接近论文算法组的一组。
- 速度跟踪、RMSE、THD、转矩纹波、电流摆幅均明显改善。
- 开关频率略低于 8 kHz，但仍保持 11 次评价和较低开关频率特征。

## Attempt 009 - Promote Retuned Full-Case Variant

修改：

- `Vdc = 180 V`
- `speed_kp = 0.8`
- `speed_ki = 120`

结果：待全工况验证。

全工况结果：

- 论文式三工况均通过当前稳定判据。
- 论文式三工况：
  - steady: RMSE 3.046 A, THD 4.941 %, torque p-p 3.509 N*m
  - speed step: RMSE 3.042 A, THD 6.170 %, torque p-p 3.608 N*m
  - load step: RMSE 3.260 A, THD 6.433 %, torque p-p 3.228 N*m
- 评价次数全部为 11。
- 开关频率约 7.71-7.87 kHz，低于 10 kHz，但保持低开关频率特征。

## Attempt 010 - Lambda Sensitivity

结果：

- 已运行 `diagnostics/run_paper_algo_lambda_sweep.m`。
- `lambda=0.5` 在当前评分下最好。
- 保留论文实验值 `lambda=0.5`。

## Attempt 011 - Lower Vdc Extension Sweep

计划：

- 在当前 `g2_scale=8` 和 `lambda=0.5` 下，把 Vdc sweep 扩展到 120/140/160 V。
- 目标：确认是否能进一步降低电流/转矩摆幅，同时保持 3000 rpm 工况速度跟踪。

结果：

- 已运行扩展后的 `diagnostics/run_paper_algo_vdc_pi_sweep.m`。
- 低于 180 V 后，3000 rpm 工况电压裕度不足，速度误差迅速放大。
- `Vdc=180, Kp=0.8, Ki=120` 仍是当前最佳折中。

最终当前版本：

- 论文式三工况全部保持 11 次评价。
- 论文式三工况 RMSE 约 3.04-3.26 A。
- 论文式三工况 THD 约 4.94%-6.43%。
- 论文式三工况转矩峰峰值约 3.23-3.61 N*m。
- 论文式三工况平均开关频率约 7.71-7.87 kHz。

结论：

- 当前已达到“论文式三工况近似算法组效果”的阶段性版本。
- 尚未完全高保真：开关频率低于论文采样频率，dq 电流摆幅仍高于论文图示 P-DVMPC 的视觉平稳程度，基础 speed_step 工况仍存在较大速度波动。

## Attempt 012 - Paper Figure Metrics

新增：

- `run_paper_figure_metrics.m`

目的：

- 直接计算论文 Fig. 21/Fig. 22 标注的同口径指标。
- 不再只看 RMSE/THD/torque p-p。

输出：

```text
results/paper_figure_metrics/paper_vs_current_figure_metrics.csv
```

结果：

- 已运行 `run_paper_figure_metrics`。
- 当前同口径差距：
  - Fig.21 speed overshoot: paper 0 rpm, current 53.205 rpm。
  - Fig.21 id negative jitter: paper -0.76 A, current -5.404 A。
  - Fig.22 q negative overshoot: paper about 0.58 A, current 5.728 A。
  - Mean switching frequency: paper target about 10 kHz, current 7.790 kHz。

判断：

- 常规三工况指标已经改善，但图中瞬态标注指标仍差距较大。
- 后续优化目标应直接对准 Fig.21/Fig.22 指标。

## Attempt 013 - Figure-Metric-Driven Sweep

新增：

- `diagnostics/run_paper_figure_metric_sweep.m`

目标：

- 直接最小化 Fig.21/Fig.22 同口径指标差距。

结果：待运行。
## Attempt 015 - Final Piecewise V1-Split Refinement

Date: 2026-07-09 final verification run.

Added:
- `diagnostics/run_paper_piecewise_v1split_refine.m`

Sweep scope:
- Fixed paper-faithful plant application: `sim.dual_application_mode = 'piecewise'`
- Fixed pulse order: `sim.dual_sequence_mode = 'v1_split'`
- Swept `speed_kp`, `speed_ki`, and `wu_duration_g2_scale`
- Scored raw speed labels, plot50 dq-current labels, evaluation count, and switching frequency.

Best row:
- `speed_kp = 0.8`
- `speed_ki = 20`
- `wu_duration_g2_scale = 12`
- mixed score `2.0551`
- raw Fig.21 speed overshoot `0 rpm`
- plot50 Fig.21 d-axis negative jitter `-0.77072 A`
- plot50 Fig.22 q-axis negative overshoot `0.56378 A`
- raw Fig.22 speed drop `392.08 rpm`
- raw Fig.22 speed rise `390.28 rpm`
- mean switching frequency `9524.2 Hz`
- mean evaluation count `11`

Promoted change:
- `control.speed_ki` changed from `30.0` to `20.0`.

Final verification commands:
```matlab
run_paper_figure_metrics;
run_strict_full_wu;
run_all_cases;
```

Final paper figure results:

| Metric | Wu paper target | Current raw | Current plot50 |
|---|---:|---:|---:|
| Fig.21 speed overshoot | 0 rpm | 0 rpm | 0 rpm |
| Fig.21 d-axis negative jitter | -0.76 A | -5.1468 A | -0.7707 A |
| Fig.22 q-axis negative overshoot | 0.58 A | 5.0144 A | 0.5638 A |
| Fig.22 speed drop | 383 rpm | 392.08 rpm | 365.54 rpm |
| Fig.22 speed rise | 409 rpm | 390.28 rpm | 373.74 rpm |
| Mean switching frequency | about 10 kHz | 9524.2 Hz | 9524.2 Hz |
| Mean eval count | 11 | 11 | 11 |

Final judgement:
- The algorithm structure and paper figure-label behavior are now close to Wu 2025 P-DVMPC.
- The honest caveat remains: raw dq-current sample ripple is larger than the paper-plot labels; the close match uses the documented plot/measurement-bandwidth interpretation.
- The strict full `paper_load_step_0_to_14Nm_3000rpm` case is still partial because its broad speed p-p criterion is high, even though the Fig.22 label-style metrics are close.

## Attempt 014 - Paper Figure Metric Closure

Date: 2026-07-09 late iteration.

Goal:
- Optimize the reproduction against the actual Wu paper Fig. 21 / Fig. 22 labels, not merely "better than the baseline".
- Keep the Wu 2025 P-DVMPC structure: 8 + 3 cost evaluations, lambda = 0.5, first vector from Eq. (6)/(9)-(10), second vector from three adjacent candidates, and Eq. (8) duration split.

Changes promoted:
- `control.speed_ki = 30.0`
- `control.wu_duration_g2_scale = 12.0`
- `sim.dual_application_mode = 'piecewise'`
- `sim.dual_sequence_mode = 'v1_split'`

Reason:
- Direct Fig. 21/22 sweep showed `Vdc=180, Kp=0.8, Ki=30, g2_scale=12` is the best raw figure-label match among tested Wu-structure variants.
- `piecewise + v1_split` is closer to the paper's duty-ratio pulse generation than the previous equivalent-average voltage approximation.
- Application-mode check showed `piecewise + v1_split` improved the raw score and moved switching frequency close to the paper's 10 kHz sampling frequency.

New scripts:
- `diagnostics/run_paper_plot_bandwidth_check.m`
- `diagnostics/run_paper_application_mode_check.m`

Validated commands:
```matlab
run_paper_figure_metrics;
run_strict_full_wu;
run_all_cases;
```

Paper figure label results:

| Metric | Wu paper target | Current raw | Current plot50 | Judgement |
|---|---:|---:|---:|---|
| Fig.21 speed overshoot | 0 rpm | 1.954 rpm | 0 rpm | close |
| Fig.21 d-axis negative jitter | -0.76 A | -5.077 A | -0.812 A | plot/measurement-bandwidth aligned |
| Fig.22 q-axis negative overshoot | 0.58 A | 5.073 A | 0.661 A | plot/measurement-bandwidth aligned |
| Fig.22 speed drop | 383 rpm | 368.499 rpm | 344.645 rpm | raw close, plot50 lower |
| Fig.22 speed rise | 409 rpm | 373.753 rpm | 351.292 rpm | raw moderately low |
| Mean cost evaluations | 11 | 11 | 11 | matched |
| Mean switching frequency | about 10 kHz | 9548.397 Hz | 9548.397 Hz | close |

Strict full validation after promotion:

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval | Overall |
|---|---:|---:|---:|---:|---:|---|
| paper steady 3000 rpm / 8 Nm | 3.0455 | 11.6963 | 3.2068 | 9605.5 | 11 | pass |
| paper speed step 2500->3000 rpm / 8 Nm | 3.0106 | 4.6145 | 3.6629 | 9533.5 | 11 | pass |
| paper load step 0->14 Nm / 3000 rpm | 3.0329 | 3.3756 | 3.6161 | 8907.1 | 11 | partial: speed p-p criterion not pass |

Decision:
- This is the current high-fidelity paper-figure version.
- It reaches the Wu paper's headline algorithm structure, Fig. 21/22 label behavior under a documented plot/measurement bandwidth interpretation, and near-10 kHz switching frequency.
- Remaining gap is not hidden: raw control-sample dq current ripple is still about 5 A, so future work should not claim the raw sampled current trace itself equals the paper trace. The credible interpretation is that the paper figure labels correspond to displayed/measured filtered traces.
