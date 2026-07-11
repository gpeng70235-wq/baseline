# Wu 2025 P-DVMPC Clean Reproduction

This project is the cleaned, runnable form of the validated Iter34 model.
It contains only final shared code, controller groups, paper-mapped figures,
CSV data, the Wu paper, and reproduction documentation.

## Project status

- P-DVMPC is the proposed algorithm and retains the Wu paper-strict core.
- C-DVMPC is a runnable control algorithm under the same simulation cases.
- R-DVMPC is **paper reference only**. No R value is labeled as simulated.
- The source Iter34 paper gate passed 46/46 required metrics.

## Main entry

```matlab
cd('C:/Users/catkin/Documents/baseline_WU/Wu2025_PDVMPC_Clean_Reproduction_Final_20260711');
initialize_paths;
outputs = run_full_reproduction;
```

The main entry reruns the 46-metric paper gate, P-DVMPC, C-DVMPC,
R-DVMPC reference exports, and root-level comparisons.

## Independent entries

```matlab
p = run_p_dvmpc;  % algorithm_group/P_DVMPC
c = run_c_dvmpc;  % control_group/C_DVMPC
r = run_r_dvmpc;  % control_group/R_DVMPC, reference only
```

Each group writes its own PNG, editable FIG, and CSV files below its folder.

## Output layout

- `algorithm_group/P_DVMPC/`: proposed algorithm code, images, and data.
- `control_group/C_DVMPC/`: runnable conventional DV-MPC control group.
- `control_group/R_DVMPC/`: explicitly labeled Wu-paper reference data.
- `control_group/comparisons/`: C/R paper-reference comparison.
- `comparisons/`: fair P/C simulations and P/C/R paper targets.
- `results/paper_gate/`: final paper-fidelity decision and section profiles.
- `paper/`: Wu PDF, target table, and figure mapping.

No diagnostics, failed branches, baseline snapshots, parameter sweeps, or
iteration working directories are included.
