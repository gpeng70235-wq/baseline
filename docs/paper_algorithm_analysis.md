# Wu 2025 DV-MPCC 论文算法解析

论文：Xuan Wu et al., "A Novel Double-Vector Model-Predictive Current Control for PMSM With Low Computational Burden and Switching Frequency", IEEE TPEL, 2025.

本文件只整理论文中用于复现的算法结构、公式和工程对应关系。不得把旧工程、参数失配创新、SMO/ESO/RLS/model-free 方法或其他非论文算法并入本项目。

## 1. 控制系统结构

论文控制对象为 2L-VSI 供电 PMSM/IPMSM。核心流程来自 Fig. 7 和 Fig. 8：

```text
measure ia, ib, ic
    -> Clarke/Park transform -> id(k), iq(k)
    -> speed PI -> id_ref, iq_ref
    -> current prediction model
    -> one-step delay compensation
    -> evaluate eight basic vectors
    -> select first optimal vector V1
    -> calculate prediction error Delta_i_er
    -> generate three second-vector candidates whose switching states differ from V1 by one leg
    -> evaluate prediction-error cost for the three candidates
    -> select second vector V2
    -> evaluate adjacent-cycle switching penalty
    -> calculate vector durations T1, T2
    -> apply V1 and V2 within one control period
    -> update previous switching state
```

### 速度环

论文 Fig. 8 给出速度 PI 模块，其输出作为 q-axis current reference，通常采用 `id_ref = 0`。论文未给出 PI 增益，因此本复现把 PI 增益列为工程实现假设，并确保 conventional baseline 与 Wu controller 使用完全相同的速度环、限幅和负载。

### 电流预测模型

PMSM d-q 连续模型由论文公式 (3) 给出；Euler 离散模型由公式 (4) 给出。实际实现中使用同一 `predict_current_step` 逻辑服务于 conventional 和 Wu controllers。

### 一步延时补偿

公式 (5) 对数字控制延时进行一拍补偿：先由当前/上一拍已作用电压预测 `i(k+1)`，再对每个候选电压预测 `i(k+2)` 并计算 cost。

### 第一矢量选择

基础 cost 来自公式 (6)。在加入相邻周期开关优化时，公式 (15) 把 `lambda * gS` 加入第一矢量选择 cost：

```text
g1_j = |id_ref - id_j(k+2)| + |iq_ref - iq_j(k+2)| + lambda * gS_j
```

本项目保留两类 cost：`current_tracking_costs` 和含开关惩罚的 `first_stage_costs`，避免只保存 total cost。

### 第二矢量候选集生成

论文第三节 B 和 Fig. 6 明确：第一开关状态确定后，第二开关状态只允许相对第一开关状态改变一个桥臂，因此每个第一矢量只有三个候选：

| First vector | First state | Second-vector candidates |
| --- | --- | --- |
| u0 | 000 | u1, u2, u4 |
| u1 | 001 | u0, u3, u5 |
| u2 | 010 | u0, u3, u6 |
| u3 | 011 | u1, u2, u7 |
| u4 | 100 | u0, u5, u6 |
| u5 | 101 | u1, u4, u7 |
| u6 | 110 | u2, u4, u7 |
| u7 | 111 | u3, u5, u6 |

prediction error 决定第二矢量评价目标；候选集合本身由 Fig. 6 的单次开关约束确定。

### 第二矢量选择

预测误差定义来自公式 (9)，误差符号分类来自公式 (10) / Fig. 4。第二预测方程为公式 (11)，其 cost 为公式 (12)，三候选版本为公式 (13)：

```text
g2_j = |0 - id_error_pred_j(k+1)| + |0 - iq_error_pred_j(k+1)|
```

只评价三候选，不允许遍历八个矢量后再假装三候选。

### 双矢量作用时间

合成电压矢量来自公式 (7)：

```text
Vopt = d1 * Vopt1 + d2 * Vopt2
```

作用时间来自公式 (8)，对任意两个矢量 `V1, V2`：

```text
T1 = g2 / (g1 + g2) * Ts
T2 = g1 / (g1 + g2) * Ts
d1 = T1 / Ts
d2 = T2 / Ts
```

其中 `g1` 使用第一矢量的 current-tracking cost，`g2` 使用第二矢量的 prediction-error cost。开关惩罚项与电流 cost 量纲不同，不用于 duration 分配。

### 开关次数计算

公式 (14)：

```text
gS_j = sum_i |Sopt2_previous(i) - Sj(i)|, i = 1,2,3
```

其中 `Sopt2_previous` 是上一控制周期最终第二开关状态，`Sj` 是当前候选第一开关状态。公式 (15) 用 `lambda * gS_j` 加入第一矢量 cost。

### 最终控制输出

优先实现分段作用：

```text
apply V1 for T1
apply V2 for T2
```

项目同时保留等效平均电压模式用于小规模验证：

```matlab
u_eq = d1 * u1 + d2 * u2;
```

等效平均电压仅是仿真近似，不把它声明为真实开关作用的完全等价。

## 2. 公式清单

| Eq. | Purpose | Inputs | Outputs | Implementation | Ambiguity |
| --- | --- | --- | --- | --- | --- |
| (1) | 2L-VSI voltage vector | Udc, SA, SB, SC | complex alpha-beta vector uj | `common/voltage_vector_table.m` | None |
| (2) | switching pattern definition | upper/lower switch states | SA, SB, SC | `common/switching_state_table.m` | None |
| (3) | PMSM d-q continuous model | id, iq, ud, uq, Rs, Ld, Lq, psi_f, omega_e | did/dt, diq/dt | `plant/ipmsm_model.m`, controller prediction helpers | Mechanical model not detailed in paper |
| (4) | Euler discrete prediction | i(k), u(k), A, B, C | i(k+1) | `controllers/*/predict_current.m` | Uses sampled omega_e within one step |
| (5) | one-step delay compensation | i(k+1), u(k+1), A, B, C | i(k+2) | `controllers/*/predict_current.m` | Initial previous voltage must be defined |
| (6) | first vector tracking cost | id_ref, iq_ref, predicted currents | g_j | `controllers/wu2025_dv_mpcc/select_first_vector.m`, conventional baseline | Norm is L1 absolute error |
| (7) | synthesized double vector | d1, d2, Vopt1, Vopt2 | Vopt | `controllers/wu2025_dv_mpcc/apply_dual_vector.m` | Piecewise vs average implementation |
| (8) | vector duration | g1, g2, Ts | T1, T2, d1, d2 | `controllers/wu2025_dv_mpcc/compute_vector_duration.m` | Denominator zero handling |
| (9) | prediction error | predicted current ip, actual current i | Delta_i_er | `select_first_vector.m`, `wu2025_controller.m` | Whether actual current is i(k) or delay-compensated state is not fully explicit |
| (10) | error sign categories | Delta_id_er, Delta_iq_er | quadrant/region | `generate_second_candidates.m` | Ties at zero use `>= 0` per paper |
| (11) | second-vector error prediction | -Delta_i_er, candidate voltage, A, B, C | prediction-error current | `select_second_vector.m` | C term in an error model is unusual but retained |
| (12) | second vector cost | zero error reference, predicted error | g2_j | `select_second_vector.m` | Full eight-vector form |
| (13) | three-candidate second cost | three candidates only | g2_j | `select_second_vector.m` | Candidate generation must stay at three |
| (14) | switching transition count | previous second switching state, candidate state | gS_j | `compute_switching_cost.m` | Previous state for first cycle |
| (15) | switching-frequency objective | tracking cost, lambda, gS_j | g1_j total | `select_first_vector.m` | Whether duration should use penalized or unpenalized g1 |

## 3. Implementation pseudocode

```text
for each control period k:
    sample id, iq, omega, theta
    iq_ref = speed_PI(omega_ref - omega)

    x_k1 = predict_current(x_k, previous_applied_voltage)

    for j = 0..7:
        x_k2_j = predict_current(x_k1, voltage_vector_j)
        tracking_cost_j = abs(id_ref - x_k2_j.d) + abs(iq_ref - x_k2_j.q)
        switching_cost_j = Hamming(previous_second_state, state_j)
        total_first_cost_j = tracking_cost_j + lambda * switching_cost_j
    choose V1 = argmin(total_first_cost)

    prediction_error = x_k2_V1 - x_k
    candidates = three switch states with Hamming(state_V1, state_candidate) == 1

    for each candidate in candidates:
        error_pred_candidate = predict_error_model(-prediction_error, voltage_candidate)
        second_cost_candidate = abs(error_pred_candidate.d) + abs(error_pred_candidate.q)
    choose V2 = argmin(second_cost)

    [T1, T2] = duration_from_costs(tracking_cost_V1, second_cost_V2, Ts)
    apply V1 for T1, V2 for T2
    previous_second_state = state_V2
```

## 4. Paper parameters used directly

Table II provides the PMSM parameters used by this project:

| Parameter | Paper value |
| --- | ---: |
| Rated voltage | 380 V |
| Rated current | 14.2 A |
| Rated torque | 8 N*m |
| Rated speed | 3000 r/min |
| Rs | 0.36 ohm |
| Ld / Lq | 1.5 mH / 1.5 mH |
| psi_f | 0.120 Wb |
| J | 0.0012 kg*m^2 |
| Pole pairs | 2 |

The paper states the experimental sampling frequency is 10 kHz and sets `lambda = 0.5`. It does not state viscous damping, DC bus mapping beyond `UDC`, speed PI gains, simulation step subdivision, or initial state handling; those are tracked in `paper_ambiguities.md` and `implementation_assumptions.md`.
