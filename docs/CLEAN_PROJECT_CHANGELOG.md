# Clean Project Changelog

## 2026-07-09

从调试工程 `Wu2025_C_DVMPC_Reproduction` 整理出独立项目 `Wu2025_PDVMPC_HiFi_Reproduction_20260709`。

### 保留内容

- 保留 `analysis/`、`common/`、`config/`、`controllers/`、`plant/`、`validation/`、`plots/`。
- 根目录只保留常用运行入口：
  - `initialize_paths.m`
  - `run_smoke_test.m`
  - `run_all_cases.m`
  - `run_paper_case_comparison.m`
  - `run_single_case.m`
  - `run_c_dvmpc_smoke.m`
  - `simulate_case.m`
  - `save_case_results.m`
- 调试脚本统一移动到 `diagnostics/`。
- 复现说明、论文歧义、参数来源、完整调试日志统一移动到 `docs/`。

### 清理内容

- 未复制旧项目中大量历史 `results/` 文件。
- 未把历史调参脚本放在根目录，避免主入口混乱。
- 新项目的 `results/` 目录由 MATLAB 运行时重新生成。

### 2026-07-09 补充

- 补回 `run_all_cases.m` 作为完整配置工况入口。
- 明确区分 `run_smoke_test` 与正式复现验证：`smoke` 只做快速链路检查，不能替代完整工况复现。
- 新增 `docs/PAPER_FIDELITY_CRITERIA.md`，明确严格判据：复现成功必须是算法组自身接近 Wu 论文 P-DVMPC 算法组，而不是只比本项目对照组好。

### 路径修改

- `initialize_paths.m` 新增 `diagnostics/`，方便后续继续调用诊断脚本。

### 当前状态

- 本版本是论文主趋势近似高保真版。
- 已复现 P-DVMPC 在评价次数、开关频率、电流 RMSE、电流 THD 上相对 C-DVMPC 的优势趋势。
- 转矩峰峰值仍未完全达到论文趋势，需要后续继续围绕论文式 (9)-(13) 深挖。
