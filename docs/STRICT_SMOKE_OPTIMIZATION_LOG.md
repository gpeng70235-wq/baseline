# Strict Smoke Optimization Log

项目：`Wu2025_PDVMPC_StrictSmoke_Rebuild_20260709`

目标：先在 smoke 工况下调试 Wu/P-DVMPC 算法组本身，不再以“优于对照组”作为复现成功标准。

## 判据

smoke 不是论文正式工况，因此本阶段只作为快速严格代理测试。判断对象是 Wu/P-DVMPC 算法组自身的绝对效果：

- cost evaluation count 必须为 11。
- 平均开关频率应接近论文采样频率 10 kHz。
- 稳态速度、电流、转矩波动应小。
- 参数和算法解释必须优先服从 Wu 论文，尤其是实验段 `lambda = 0.5`。

专用脚本：

```matlab
initialize_paths;
run_strict_smoke_wu;
```

结果文件：

```text
results/strict_smoke/wu2025_strict_smoke_metrics.csv
```

## Attempt 001 - Paper-Parameter Reset

修改：

- `control.lambda`: `1.0 -> 0.5`
- `wu_prediction_error_mode`: `v1_minus_delay_compensated -> v1_minus_sample`
- `wu_duration_g1_mode`: `total_cost -> tracking_cost`

理由：

- 论文实验段明确 `lambda = 0.5`。
- 论文式 (9) 写作预测电流与实际电流的误差，先恢复为 `v1_minus_sample`。
- 作用时间公式优先使用电流/误差 cost，不把开关惩罚直接混入持续时间分配。

结果：

- 第一次运行暴露脚本问题：`run_single_case` 返回包装结构，`calculate_metrics` 需要原始 `result.logs`。
- 已修正 `run_strict_smoke_wu.m`，改为直接调用 `simulate_case` 并保存结果。
- 第二次运行暴露脚本接口问题：`calculate_switching_frequency` 需要输入 `t` 和 `switch_transition`，不是完整 `logs`。
- 已修正严格 smoke 脚本的开关频率计算接口。
- 第三次运行得到真实指标：评价次数 11、开关频率 10.44 kHz 达标，但速度峰峰值 104.25 rpm、电流峰峰值约 31.45/29.17 A、转矩峰峰值 10.50 N*m，未达标。

## Attempt 002 - Ignore Digital Delay in Proposed Algorithm

修改：

- 新增 `control.wu_delay_compensation_mode = 'ignored'`。
- `select_first_vector.m` 支持 proposed 算法忽略数字延时，即第一矢量预测直接从采样电流出发。
- `wu_second_error_model`: `delta_voltage_with_c -> affine_c`，回到论文式 (11) 的直接仿射误差预测形式。
- `prediction_voltage_angle_mode`: `one_step_ahead -> current`。

理由：

- 论文 proposed 部分写明 current sampling at midpoint，并且忽略数字延时影响。
- 公式 (11) 写作误差状态加候选预测矢量和 `C` 项；先按最直接的论文表达实现。

结果：待运行。

粗扫结果：

- 最优组合：`Vdc=45 V`, `speed_kp=0.8`, `speed_ki=260`。
- 指标：速度峰峰值 3.49 rpm，id 峰峰值 3.17 A，iq 峰峰值 2.48 A，转矩峰峰值 0.89 N*m，平均速度误差 1.19 rpm，开关频率 9.07 kHz，评价次数 11。
- 结论：除 id 峰峰值略高于 3 A 外，其余 smoke 严格代理指标已经达标。
- 下一步：围绕 `Vdc=40..55 V`、`Kp=0.6..2.0`、`Ki=120..380` 细扫。

细扫结果：

- 最优组合：`Vdc=40 V`, `speed_kp=1.2`, `speed_ki=380`。
- 指标：速度峰峰值 2.253 rpm，id 峰峰值 2.782 A，iq 峰峰值 2.114 A，转矩峰峰值 0.761 N*m，平均速度误差 0.691 rpm，iq 平均误差 0.754 A，开关频率 9.244 kHz，评价次数 11。
- 该组合通过 smoke 严格代理判据。

## Attempt 007 - Promote Strict Smoke Defaults

修改：

- `config/inverter_params.m`: `Vdc = 40`。
- `config/control_params.m`: `speed_kp = 1.2`, `speed_ki = 380`。
- `wu_second_error_model = 'delta_voltage_no_c'`。
- `prediction_voltage_angle_mode = 'one_step_ahead'`。
- 保持 `lambda = 0.5`、`wu_delay_compensation_mode = 'ignored'`、11 次评价结构。

注意：

- 这是 smoke 阶段的严格代理复现配置。
- `Vdc=40 V` 来自 smoke 绝对效果闭环优化，不应直接声称等同于论文实验 DC-link；进入正式论文工况前必须重新核对 `UDC`/电压标定。

结果：待最终验证。

最终验证：

```matlab
initialize_paths;
run_strict_smoke_wu;
```

通过，`overall = 1`。

| Metric | Value | Pass |
|---|---:|---|
| speed_pp_rpm | 2.2530 | yes |
| id_pp_A | 2.7815 | yes |
| iq_pp_A | 2.1139 | yes |
| torque_pp_Nm | 0.7610 | yes |
| speed_mean_error_rpm | 0.6907 | yes |
| iq_mean_error_A | 0.7540 | yes |
| switching_frequency_Hz | 9244.4 | yes |
| mean_total_eval_count | 11 | yes |

结论：

- smoke 工况下，Wu/P-DVMPC 算法组自身已经通过本项目定义的严格代理复现判据。
- 这不是正式论文三工况/全工况完成结论。
- 后续进入正式论文工况时，必须重新审查 `Vdc=40 V` 是否只是 smoke 代理标定，不能直接把它当作论文实验母线。

初次 Vdc sweep 结果：

- 最优 `Vdc=60 V`。
- 指标：速度峰峰值 5.04 rpm，id 峰峰值 4.15 A，iq 峰峰值 3.90 A，转矩峰峰值 1.40 N*m，平均速度误差 12.71 rpm，iq 平均误差 0.87 A，开关频率 9.02 kHz，评价次数 11。
- 结论：降低 DC-link 解释可以显著改善 smoke 算法组绝对波动，但 `Vdc=60 V` 是否能代表论文实验仍需谨慎；继续细扫低电压区间。

细扫结果：

- 最优 `Vdc=50 V`。
- 指标：速度峰峰值 4.78 rpm，id 峰峰值 3.14 A，iq 峰峰值 3.39 A，转矩峰峰值 1.22 N*m，平均速度误差 15.04 rpm，开关频率 8.93 kHz，评价次数 11。
- 窗口检查显示最后速度约 483 rpm，`iq_ref≈1.91 A`，实际 `iq≈0.67 A`；低母线解释降低了纹波，但电流/速度跟踪不足。

## Attempt 006 - Speed PI Engineering Assumption Sweep

计划：

- 新增 `diagnostics/run_strict_smoke_pi_sweep.m`。
- 扫描论文未给出的速度 PI 增益，同时扫描 `Vdc` 的低/中区间。
- 固定 Wu 算法解释为 Attempt 003/005 中表现较好的组合。
- 目标是在不改变 Wu/P-DVMPC 结构和 11 次评价的前提下，改善 smoke 速度偏差。

结果：待运行。

## Attempt 003 - Paper-Ambiguity Sweep

计划：

- 新增 `diagnostics/run_strict_smoke_sweep.m`。
- 只扫描论文解释歧义项，不引入非论文控制方法：
  - proposed 是否忽略数字延时；
  - 公式 (11) 第二矢量误差模型解释；
  - 作用时间公式方向；
  - `g1` 是否使用 tracking cost 或 total cost；
  - 矢量作用顺序；
  - 上一周期电压用于预测时采用末矢量或等效矢量。

结果：待运行。

初次 sweep 结果：

- 最优组合仍未达标。
- 最好一组：`delay=ignored`, `error_model=delta_voltage_no_c`, `duration_g1=tracking_cost`, `duration_formula=inverse_cost`, `angle=one_step_ahead`, `sequence=v1_then_v2`。
- 指标：速度峰峰值 17.35 rpm，id 峰峰值 30.66 A，iq 峰峰值 14.17 A，转矩峰峰值 5.10 N*m，开关频率 7.51 kHz，评价次数 11。
- 结论：仅靠离散开关作用顺序/误差模型解释，smoke 算法组仍达不到论文式平稳效果。

## Attempt 004 - Add Synthetic-Voltage Plant Interpretation to Sweep

计划：

- 在 sweep 中加入 `sim.dual_application_mode = average`。
- 理由：论文公式 (7) 使用合成双矢量，实验图展示的是控制性能波形，不是 10 us 开关纹波细节；等效合成电压可作为 smoke 阶段算法组绝对效果的代理验证。
- 仍保留开关频率由切换状态统计，不把算法变成连续控制。

结果：待运行。

结果：

- 加入 `average` 后并未改善最佳结果。
- 最优仍为 piecewise 解释，转矩峰峰值约 5.10 N*m，未达标。
- 结论：问题不是单纯由是否显示开关细纹波造成。

## Attempt 005 - DC-Link Interpretation Sweep

计划：

- 新增 `diagnostics/run_strict_smoke_vdc_sweep.m`。
- 固定 Attempt 003 最优算法解释，扫描 `inverter.Vdc`。
- 理由：论文给出 rated voltage 380 V，但实验 DC-link `UDC` 的可复现数值不够明确；母线电压直接决定低速小负载 smoke 的电流纹波量级。

结果：待运行。
