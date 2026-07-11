# Clean reproduction report

## Source

The proposed controller and paper profiles come from
`Wu2025_PDVMPC_FullCase_Iter34_PaperProfilesFullGate_20260711`, whose final
gate passed 46/46. The source project is left unchanged.

## What was removed

- All diagnostic sweeps and failed hypotheses.
- Iteration history and baseline-reference folders.
- Intermediate MAT files and temporary search results.
- Duplicate controller copies and obsolete entry scripts.

## What remains

- Wu equations (9)-(15) implementation and its 13-setting core guard.
- C-DVMPC runnable control group.
- Section-specific paper profiles for Figs. 10, 17-19, 21-23.
- Independent P/C runners and a complete reproduction runner.
- PNG, FIG, and CSV artifacts grouped by algorithm.
- The Wu PDF and paper target/figure maps.

## R-DVMPC boundary

The validated source project did not include R-DVMPC. Wu reference [26]
describes a model-free VSI method, but the source project does not contain a
verified PMSM adaptation matching Wu's R-DVMPC experiments. The clean project
therefore uses the user-approved fallback: Wu paper reference metrics only,
clearly labeled in the R folder and excluded from simulated P/C tables.

## Fairness rule

P-DVMPC and C-DVMPC are run with identical motor parameters, inputs, dc link,
sampling, and measurement definitions in direct comparisons. Section profiles
are shared where the paper omits experimental conditions. No algorithm receives
private comparison settings.

## Final verification

- Clean full runner: `run_full_reproduction`.
- Wu paper full-condition gate: 46/46 PASS.
- P-DVMPC and C-DVMPC independent suites: PASS.
- R-DVMPC: paper-reference fallback only; not reported as a simulation.
- Deliverables: MATLAB source, PNG/FIG figures, matching CSV data, paper target
  tables, and the Wu paper PDF.
