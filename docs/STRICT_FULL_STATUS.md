# Strict Full-Case Status

日期：2026-07-09

当前阶段：已完成第一轮从 strict smoke 向全工况扩展。

## 当前结论

全工况尚未严格复现成功。

已经达到：

- Wu/P-DVMPC 全部工况保持 11 次 cost evaluation。
- 论文式三工况速度跟踪已基本可用，平均速度误差约 3-4 rpm。
- 论文式三工况 THD 已能计算，约 4.23%-7.66%。
- 多数工况平均开关频率在 8-12 kHz 代理范围内。

尚未达到：

- 全工况电流峰峰值仍偏大，约 18-23 A 量级。
- 全工况转矩峰峰值仍偏大，约 6-8 N*m 量级。
- 当前严格稳定/纹波判据 0/7 工况通过。

## 当前默认配置

```matlab
inverter.Vdc = 300;
control.lambda = 0.5;
control.speed_kp = 1.2;
control.speed_ki = 120.0;
control.wu_delay_compensation_mode = 'ignored';
control.wu_second_error_model = 'delta_voltage_no_c';
control.wu_duration_g1_mode = 'tracking_cost';
control.prediction_voltage_angle_mode = 'one_step_ahead';
sim.dual_application_mode = 'average';
```

## 关键结果文件

```text
results/strict_full/wu2025_strict_full_metrics.csv
results/strict_full/strict_full_param_sweep.csv
results/strict_full/strict_full_algorithm_sweep.csv
results/tables/paper_case_c_dvmpc_wu_metrics.csv
```

## 对照组状态

已补跑 C-DVMPC 对照组。当前结论：对照组只在部分结构性指标上和论文一致，性能指标不完全一致。

一致的部分：

- C-DVMPC 每周期 cost evaluation count 为 54。
- Wu/P-DVMPC 每周期 cost evaluation count 为 11。
- C-DVMPC 平均开关频率总体高于 Wu/P-DVMPC。

不一致的部分：

- 论文式三工况中，当前 C-DVMPC 的电流 RMSE、THD 和转矩峰峰值均明显低于 Wu/P-DVMPC。
- 这表示当前对照组偏强，不能作为“论文对照组已经对齐”的证据。
- 因此，算法组未达标不能简单归因于输入工况；当前更可能是 Wu/P-DVMPC 第二矢量预测、占空比分配或电压标定仍未高保真。

当前论文式三工况 C-DVMPC 指标：

| Case | RMSE A | THD % | Torque p-p Nm | Switching Hz | Eval |
|---|---:|---:|---:|---:|---:|
| paper steady 3000 rpm 8 Nm | 5.1463 | 5.9034 | 4.2873 | 10205.3 | 54 |
| paper speed step 2500->3000 rpm 8 Nm | 5.2162 | 5.6205 | 3.9518 | 10048.0 | 54 |
| paper load step 0->14 Nm 3000 rpm | 5.6714 | 3.2005 | 2.9309 | 10036.0 | 54 |

## 下一步

继续推进时，不应再只调速度 PI。主要应回到 Wu 论文式 (9)-(13) 和公式 (8)：

- 第二矢量预测误差的坐标和输入定义；
- 第二矢量候选的方向/区域映射是否和 Fig. 4/Fig. 6 完全一致；
- 占空比分配是否应使用另一种 `g1/g2` 标定或归一化；
- `UDC` 与论文实验平台电压的标定。
