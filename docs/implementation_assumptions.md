# Engineering Implementation Assumptions

This file records implementation choices not fully specified by Wu et al. 2025.

| ID | Assumption | Reason | Affected files |
| --- | --- | --- | --- |
| A1 | Initial previous switching state is u0 = [0 0 0]. | Eq. (14) needs previous second SS, but the first-cycle initialization is not specified. | `config/control_params.m`, controllers |
| A2 | Initial previous applied voltage is [0; 0] in dq axes. | Required for one-step delay compensation at k=0. | `simulate_case.m`, controllers |
| A3 | Main Wu simulation applies V1 for T1 then V2 for T2. | Paper gives duty ratio and pulse generation but not an explicit subinterval ordering. | `apply_dual_vector.m` |
| A4 | Equivalent-average mode is only a validation approximation. | Useful for comparing integration behavior; not treated as exact switching physics. | `apply_dual_vector.m` |
| A5 | If `g1 + g2` is below tolerance and both costs are numerically zero, use equal split. | Eq. (8) otherwise has a zero denominator. This is logged as a numerical protection. | `compute_vector_duration.m` |
| A6 | Duration calculation uses unpenalized current/error costs, not lambda-penalized first-stage total cost. | The lambda term has switching-count units and is not suitable for duty allocation. | `wu2025_controller.m` |
| A7 | Speed PI gains are engineering assumptions and are shared by all controllers. | The paper does not provide gains. | `config/control_params.m` |
| A8 | Vdc is initialized to 380 V from rated voltage in Table II. | The paper's Table I uses UDC and Table II gives rated voltage only. | `config/inverter_params.m`, `parameter_source_table.md` |
| A9 | Viscous damping B is set to a small positive value. | The paper provides J but not B. | `config/motor_params.m` |
| A10 | Prediction error is computed as first-stage predicted current minus current sampled at the controller input. | Eq. (9) is explicit as `ip - i`, but timing language is not completely unambiguous. | `select_first_vector.m`, `wu2025_controller.m` |
| A11 | The previous voltage used for delay compensation is the previous control period's equivalent alpha-beta voltage transformed at the current rotor angle. | The paper does not specify how the one-step compensation voltage should be represented after a dual-vector period in this simulation plant. | `simulate_case.m`, `select_first_vector.m`, `conventional_controller.m` |
| A12 | Initial smoke and nominal cases use moderate load torque below rated torque. | The current limit is kept close to the rated current while the paper's rated torque would require a larger q-axis current in this simplified model. | `config/test_cases.m`, `config/control_params.m` |
