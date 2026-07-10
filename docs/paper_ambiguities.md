# Wu 2025 复现歧义清单

本文件记录论文未完全明确、但工程实现必须作出选择的事项。所有实现选择必须同步记录到 `implementation_assumptions.md`，不得在代码中静默假设。

| Topic | Paper status | Implementation decision |
| --- | --- | --- |
| Zero vectors u0=000 and u7=111 | Table I 分别列出两个零矢量；Fig. 6 也把 u0/u7 作为不同 switching pattern 处理。 | 作为两个独立开关状态处理，电压均为零。 |
| First/second vector order | Fig. 5(c) 和公式 (7) 只给出合成，文本没有给出 PWM 子区间排序细节。 | 默认 `V1 for T1` 后 `V2 for T2`，并保留 equivalent-average 模式用于验证。 |
| Piecewise vs average voltage | 论文说 pulse generation according to duty ratio，但没有给出本仿真中连续 plant 的具体积分方式。 | 主仿真采用 piecewise application；平均电压只作为工程近似验证。 |
| Duty denominator zero | 公式 (8) 未说明 `g1 + g2 = 0` 的处理。 | 若分母小于容差且两个 cost 近零，使用 `T1=T2=Ts/2` 并记录 warning；其他非法情况报错。 |
| Negative or overflow duration | 公式 (8) 理论上用非负 cost 产生合法时间，但未说明数值异常处理。 | 显式检查 NaN/Inf/negative/overflow；不为美化结果随意 clipping。 |
| Previous switching state for first cycle | 公式 (14) 需要上一周期第二 SS，论文未给初值。 | 初始 previous state 设为 u0(000)，记录为工程假设。 |
| Prediction error actual current reference | 公式 (9) 写作 `ip - i`，但文字描述跨 k/k+1/k+2，未完全说明与 delay-compensated state 的对应。 | 采用第一阶段 V1 的 `i(k+2)` 与当前采样 `i(k)` 的差作为 `Delta_i_er`；该选择在报告中保留风险说明。 |
| Formula (11) includes C in error model | 对 error dynamics 加入 PMSM affine term `C` 从建模角度不直观，但论文公式包含 `+C`。 | 严格保留 `+C`，不替换为常见 error-only 模型。 |
| Whether lambda enters duration | 公式 (15) 的 total cost 含 switching penalty，但公式 (8) 的 duration 基于 cost-function values；量纲不同。 | duration 使用未加 switching penalty 的 first current cost 和 second error cost；switching penalty 只用于选 V1。 |
| Speed PI parameters | 论文 Fig. 8 有速度 PI，但 Table II 未列 PI gains。 | 使用固定工程假设参数；conventional 与 Wu 完全相同。 |
| DC bus voltage | Table II 给额定电压 380 V，Table I 使用 `UDC`，未说明实验 DC bus 数值。 | 初始使用 `Vdc=380 V` 作为 Table II 来源参数；若后续需对齐实验硬件，应单独修订参数来源表。 |
| Viscous damping B | 论文未给机械阻尼。 | 设为小正数工程假设，且两控制器共享。 |
| Current THD computation window | 论文给 THD 图但未给 FFT 窗口细节。 | 使用稳态后半段、基于平均电角频率的 FFT 近似。 |
| Switching frequency definition | 论文以平均 switching frequency 和 first eight cycles switching times 展示，但未给统一计算公式。 | 保存平均每周期桥臂翻转数、总翻转频率和按三相平均的 leg frequency。 |
| Previous voltage in delay compensation after dual-vector period | 论文给出 one-step compensation，但没有说明双矢量周期后用于下一次补偿的电压应取 V1、V2 还是合成等效电压。 | 使用上一控制周期的等效 alpha-beta 电压，并在当前转子角下变换到 dq。该选择记录为工程假设。 |
