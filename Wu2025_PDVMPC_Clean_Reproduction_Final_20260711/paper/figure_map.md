# Paper figure map

| Wu paper content | Clean output | Scope |
|---|---|---|
| Figs. 13-15 computational/switching behavior | `paper_Fig14_15_switching_and_burden` | P and C folders |
| Fig. 16 steady-state behavior | `paper_Fig16_steady_state` | P and C folders |
| Fig. 17 resistance robustness | `paper_Fig17_robustness_Rs` | P and C folders |
| Fig. 18 inductance robustness | `paper_Fig18_robustness_Ls` | P and C folders |
| Fig. 19 flux-linkage robustness | `paper_Fig19_robustness_psi_f` | P and C folders |
| Fig. 21 speed step | `paper_Fig21_speed_step` | P and C folders |
| Fig. 22 load-torque step | `paper_Fig22_load_torque_step` | P and C folders |
| Fig. 23 current step | `paper_Fig23_current_step` | P and C folders |
| P/C identical-condition metrics | `simulated_P_vs_C_metrics` | root comparisons |
| P/C speed and load overlays | `simulated_P_vs_C_*` | root comparisons |
| P/C/R key Wu targets | `paper_targets_P_C_R` | root comparisons |
| C/R Wu target comparison | `paper_reference_C_vs_R` | control comparisons |
| R-DVMPC robustness | `paper_reference_R_robustness_*` | R folder, reference only |

Every generated figure is saved as PNG and MATLAB FIG. Its source data is
saved as CSV in the corresponding `data` directory.
