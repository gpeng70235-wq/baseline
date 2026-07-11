function outputs = run_c_dvmpc()
%RUN_C_DVMPC Run the conventional double-vector controller.
root = initialize_paths();
output_root = fullfile(root, 'control_group', 'C_DVMPC');
outputs = run_algorithm_suite('c_dvmpc', 'C-DVMPC', output_root);
end
