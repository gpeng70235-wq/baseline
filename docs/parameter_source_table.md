# Parameter Source Table

| Parameter | Value | Source | Tuned? | Notes |
| --------- | ----: | ------ | ------ | ----- |
| rated_voltage | 380 V | Paper Table II | No | Rated voltage; also used as initial Vdc assumption. |
| rated_current | 14.2 A | Paper Table II | No | Used for current limit sanity checks. |
| rated_torque | 8 N*m | Paper Table II | No | Used in nominal/load-step cases. |
| rated_speed_rpm | 3000 r/min | Paper Table II | No | Used in nominal case. |
| Rs | 0.36 ohm | Paper Table II | No | PMSM stator resistance. |
| Ld | 1.5e-3 H | Paper Table II | No | d-axis inductance. |
| Lq | 1.5e-3 H | Paper Table II | No | q-axis inductance. |
| psi_f | 0.120 Wb | Paper Table II | No | Permanent magnet flux linkage. |
| J | 0.0012 kg*m^2 | Paper Table II | No | Rotor inertia. |
| pole_pairs | 2 | Paper Table II | No | Pole-pair number. |
| Vdc | 380 V | Engineering assumption from rated voltage | No | Paper does not explicitly state DC-link voltage. |
| Ts_control | 1e-4 s | Paper experimental sampling frequency | No | 10 kHz. |
| Ts_simulation | 1e-5 s | Engineering implementation assumption | No | Used for plant substeps during piecewise vector application. |
| lambda | 0.5 | Paper Section V | No | Experimental value; also supported by Section IV range study. |
| B | 1e-4 N*m*s/rad | Engineering implementation assumption | No | Viscous damping not given in paper. |
| speed_kp | 0.12 | Engineering implementation assumption | Yes | Shared by both controllers; not claimed as paper parameter. |
| speed_ki | 18.0 | Engineering implementation assumption | Yes | Shared by both controllers; not claimed as paper parameter. |
| id_ref | 0 A | Standard PMSM current control assumption | No | Paper Fig. 8 implies current references but does not list id strategy. |
| current_limit | 18 A | Engineering implementation assumption | Yes | Slightly above rated current for transient tests; shared by both controllers. |
