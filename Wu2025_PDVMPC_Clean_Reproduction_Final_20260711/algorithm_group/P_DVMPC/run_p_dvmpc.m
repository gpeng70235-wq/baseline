function outputs = run_p_dvmpc()
%RUN_P_DVMPC Run the proposed Wu 2025 controller and generate its artifacts.
root = initialize_paths();
output_root = fullfile(root, 'algorithm_group', 'P_DVMPC');
outputs = run_algorithm_suite('wu2025', 'P-DVMPC', output_root);
end
