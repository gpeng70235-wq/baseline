# Verification 2026-07-09

验证目录：

```text
C:\Users\catkin\Documents\baseline_WU\Wu2025_PDVMPC_HiFi_Reproduction_20260709
```

验证命令：

```matlab
cd('C:\Users\catkin\Documents\baseline_WU\Wu2025_PDVMPC_HiFi_Reproduction_20260709');
initialize_paths;
run_smoke_test;
run_all_cases;
run_paper_case_comparison;
```

MATLAB 版本入口：

```text
D:\software\MATLAB R2024b\bin\matlab.exe
```

## 结果

- `run_smoke_test` 通过，仅作为快速链路检查。
- `run_all_cases` 通过，覆盖当前配置的 smoke、nominal steady state、speed step、load torque step。
- `run_paper_case_comparison` 通过，覆盖三组论文式对比工况。
- 已生成并保留关键 CSV 表格：

```text
results/tables/paper_case_c_dvmpc_wu_metrics.csv
results/tables/smoke_c_dvmpc_vs_wu2025.csv
results/tables/nominal_steady_state_c_dvmpc_vs_wu2025.csv
results/tables/speed_step_c_dvmpc_vs_wu2025.csv
results/tables/load_torque_step_c_dvmpc_vs_wu2025.csv
```

## 复现状态

本次整理没有改变核心算法参数，验证结果与整理前一致：

- Wu/P-DVMPC: 11 次代价函数评价。
- C-DVMPC: 54 次代价函数评价。
- 三个论文式工况中，Wu/P-DVMPC 的平均开关频率、电流 RMSE、电流 THD 均低于 C-DVMPC。
- 转矩峰峰值仍未完全对齐论文趋势，详见 `REPRODUCTION_STATUS.md`。

## 清理动作

为保持项目简洁，本次验证后删除了可重新生成的重型输出：

- `results/c_dvmpc/`
- `results/wu2025/`
- `results/figures/`

保留了轻量 CSV 表格，便于快速查看当前版本结果。
