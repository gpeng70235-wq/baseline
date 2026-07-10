## Latest High-Fidelity Entry Point

Latest status file:

```text
docs/HIGH_FIDELITY_STATUS_20260709.md
```

Current default variant:

```matlab
inverter.Vdc = 180;
control.lambda = 0.5;
control.speed_kp = 0.8;
control.speed_ki = 20.0;
control.wu_duration_g2_scale = 12.0;
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_split';
```

Verification commands already run successfully:

```matlab
run_paper_figure_metrics;
run_strict_full_wu;
run_all_cases;
```

Headline result: the Wu 2025 P-DVMPC structure is preserved at 8 + 3 = 11 evaluations. Fig.21/Fig.22 paper-label metrics are close under the documented plot/measurement-bandwidth interpretation, with mean switching frequency about 9.52 kHz.

# Wu 2025 P-DVMPC Paper Algorithm Iterative Reproduction

这是一个隔离项目，用来迭代 Wu/P-DVMPC 算法组，使其在论文式三工况下接近 Wu 2025 论文算法组效果。当前阶段只判断算法组自身的绝对效果，不以“比对照组好”为成功依据。

## 快速运行

在 MATLAB 中进入本目录，然后运行：

```matlab
initialize_paths;
run_strict_full_wu;
```

当前全工况尚未严格复现成功。状态见：

`docs/PAPER_ALGO_STATUS.md`

## 目录结构

```text
analysis/      指标计算与结果分析
common/        电压矢量、坐标变换、双矢量切换等公共函数
config/        电机、逆变器、仿真、控制参数
controllers/   C-DVMPC 与 Wu/P-DVMPC 控制器
plant/         PMSM 离散仿真模型
validation/    论文式工况定义
diagnostics/   全工况参数和算法解释 sweep 脚本
docs/          复现状态、假设、完整调试记录
results/       运行后自动生成结果
```

## 当前结论

当前已完成多轮算法组迭代：

- 评价次数：11。
- 论文式三工况 RMSE：约 3.04-3.26 A。
- 论文式三工况 THD：约 4.94%-6.43%。
- 论文式三工况转矩峰峰值：约 3.23-3.61 N*m。

限制：

- 开关频率约 7.7-7.9 kHz，低于 10 kHz 采样频率。
- 基础 speed_step 工况仍有较大速度波动。
- 当前是近似版本，不是完全高保真最终版。

## 当前核心配置

关键参数位于：

- `config/control_params.m`
- `config/simulation_params.m`

当前 Wu/P-DVMPC 变体严格保留论文中的 8 + 3 = 11 次评价结构，并使用已验证的主趋势最优组合。
