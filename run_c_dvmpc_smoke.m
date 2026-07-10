function outputs = run_c_dvmpc_smoke()
%RUN_C_DVMPC_SMOKE Minimal validation for the C-DVMPC baseline.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();
cases = test_cases();
case_cfg = cases(1);

result = simulate_case(case_cfg, 'c_dvmpc', motor, inverter, control, sim);
validate_full_simulation(result);
metrics = calculate_metrics(result);
save_case_results(result, metrics);

outputs.result = result;
outputs.metrics = metrics;
fprintf('C-DVMPC smoke completed: RMSE=%.6g A, eval_count=%.6g\n', ...
    metrics.current_rmse_A, metrics.mean_total_eval_count);
end
