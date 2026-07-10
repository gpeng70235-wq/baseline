function outputs = run_smoke_test()
%RUN_SMOKE_TEST Run the shortest validation case for C-DVMPC and Wu.
outputs = run_single_case('smoke', 'both');
validate_vector_logic(outputs.c_dvmpc.result);
validate_duty_ratio(outputs.c_dvmpc.result);
validate_cost_evaluation_count(outputs.c_dvmpc.result);
validate_vector_logic(outputs.wu2025.result);
validate_duty_ratio(outputs.wu2025.result);
validate_cost_evaluation_count(outputs.wu2025.result);
fprintf('Smoke test completed for C-DVMPC and Wu 2025 controllers.\n');
end
