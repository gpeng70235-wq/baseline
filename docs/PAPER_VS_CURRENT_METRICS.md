# Paper Metrics vs Current Reproduction

日期：2026-07-09

项目：`Wu2025_PDVMPC_PaperAlgo_Iterative_20260709`

## 说明

本文件只比较 Wu/P-DVMPC 算法组自身效果，不以“是否优于本项目 C-DVMPC 对照组”作为成功标准。

论文没有给出所有指标的精确数值表。部分目标来自文字描述和图形标注，因此分为：

- **明确数值**：论文表格、图中直接标注或正文明确写出的数值。
- **图形/文字目标**：论文只给出波形或定性描述，需要后续从图中估读或人工标定。
- **当前实测**：本项目运行 `run_strict_full_wu` 得到的数值。

## 论文明确目标

| 项目 | Wu 论文 P-DVMPC 指标 | 当前项目指标 | 当前状态 |
|---|---:|---:|---|
| cost evaluation count | 11 | 11 | 达到 |
| 实验采样频率 | 10 kHz | 10 kHz 控制采样 | 达到 |
| 实验 lambda | 0.5 | 0.5 | 达到 |
| 平均开关频率 | 接近/等同采样频率 10 kHz；Fig. 14/15 中 P-DVMPC 为最低，标注为 15 times | 7.71-7.87 kHz | 偏低 |
| 速度阶跃超调 | Fig. 21(c): 0 rpm overshoot | 当前未直接计算 overshoot；稳态窗口 speed p-p 为 13.08 rpm | 需补充同口径指标 |
| 速度阶跃 d 轴负抖动 | Fig. 21(c): -0.76 A | 当前 paper speed step 的 id p-p 为 10.22 A | 未达到图示平稳度 |
| 负载阶跃 q 轴负超调 | Fig. 22(c): 最小，图中标注约 0.58 A | 当前 paper load step 的 iq p-p 为 8.97 A | 未达到图示平稳度 |
| 电流阶跃响应时间 | Table IV: 3.7 ms | 当前未跑 Fig. 23 电流阶跃测试 | 未验证 |
| Table V 综合评价 | steady-state very good, transient fast, burden low, switching frequency low | 计算量低；论文式三工况较平稳；开关频率偏低 | 部分达到 |

## 论文式三工况当前实测

结果文件：

```text
results/strict_full/wu2025_strict_full_metrics.csv
```

| 工况 | 当前 RMSE A | 当前 THD % | 当前转矩峰峰值 Nm | 当前开关频率 Hz | 当前评价次数 | 当前 speed p-p rpm | 当前 id p-p A | 当前 iq p-p A |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 3000 rpm / 8 Nm | 3.0458 | 4.9411 | 3.5089 | 7864.9 | 11 | 13.8890 | 10.3387 | 9.7469 |
| 2500->3000 rpm / 8 Nm | 3.0421 | 6.1701 | 3.6082 | 7874.2 | 11 | 13.0781 | 10.2225 | 10.0228 |
| 0->14 Nm / 3000 rpm | 3.2596 | 6.4329 | 3.2280 | 7708.9 | 11 | 9.3782 | 9.6543 | 8.9667 |

## 基础全工况当前实测

| 工况 | 当前 RMSE A | 当前转矩峰峰值 Nm | 当前开关频率 Hz | 当前评价次数 | 当前 speed p-p rpm | 当前 id p-p A | 当前 iq p-p A |
|---|---:|---:|---:|---:|---:|---:|---:|
| smoke | 3.1139 | 2.9187 | 7105.3 | 11 | 5.7166 | 8.8395 | 8.1074 |
| nominal_steady_state | 2.9591 | 3.3490 | 7065.7 | 11 | 7.5869 | 8.9836 | 9.3027 |
| speed_step | 2.9126 | 5.9581 | 6990.9 | 11 | 142.2320 | 9.3580 | 16.5503 |
| load_torque_step | 2.9680 | 3.4883 | 7049.0 | 11 | 24.3803 | 8.9664 | 9.6896 |

## 论文目标与当前差距

| 维度 | 论文算法组效果 | 当前项目效果 | 差距判断 |
|---|---|---|---|
| 计算量 | 11 次 cost evaluation | 11 次 | 已对齐 |
| lambda | 实验取 0.5 | 0.5 | 已对齐 |
| 开关频率 | 接近 10 kHz，同时低于 C-DVMPC/R-DVMPC | 约 7.7-7.9 kHz | 偏低，但保持低开关特征 |
| 稳态性能 | Fig. 16(c): speed/current 几乎无振动 | paper steady: speed p-p 13.89 rpm, id/iq p-p 10.34/9.75 A | 仍不够平滑 |
| 速度阶跃 | Fig. 21(c): 0 rpm overshoot，d 轴负抖动 -0.76 A | paper speed step: speed p-p 13.08 rpm, id/iq p-p 10.22/10.02 A | 动态趋势可用，但电流波动仍大 |
| 负载阶跃 | Fig. 22(c): 速度跌落/恢复较小，q 轴负超调最小 | paper load step: speed p-p 9.38 rpm, iq p-p 8.97 A | 速度较平稳，q 轴波动仍大 |
| THD | 论文没有给三工况精确 THD 表；Fig. 9/10 表示 P-DVMPC THD 和 steady performance 较优 | 4.94%-6.43% | 数值可用，但缺少同口径论文表格直接比对 |
| 转矩峰峰值 | 论文未给同口径 torque p-p 数值 | 3.23-3.61 Nm | 无法直接数值对表；从波形平稳度看仍偏大 |

## 当前结论

当前版本已经达到：

- 论文算法组的 11 次评价结构。
- 论文实验 `lambda = 0.5`。
- 论文式三工况速度误差较小。
- 论文式三工况 RMSE/THD/转矩峰峰值相比前几版明显改善。

当前尚未达到：

- 论文图中 P-DVMPC “almost no vibrations in speed and currents”的视觉平稳程度。
- Fig. 21(c) 中速度阶跃 0 rpm overshoot 和 d 轴负抖动 -0.76 A 的同口径表现。
- 平均开关频率接近 10 kHz 的要求。

## 后续建议

下一步应补两个同口径指标脚本：

1. `paper_speed_step_2500_to_3000rpm_8Nm` 的 overshoot 计算，直接对比 Fig. 21(c) 的 0 rpm。
2. `id/iq` 负向超调和局部 step window 指标，直接对比 Fig. 21/22 中标注的 -0.76 A、0.58 A 等图中数值。

只有这些同口径指标补齐后，才能更严格地判断“相近”还是只是“趋势改善”。
