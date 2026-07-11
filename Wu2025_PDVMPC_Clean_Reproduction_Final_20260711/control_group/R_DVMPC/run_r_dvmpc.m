function outputs = run_r_dvmpc()
%RUN_R_DVMPC Generate the explicitly labeled Wu-paper R-DVMPC reference set.
root = initialize_paths();
output_root = fullfile(root, 'control_group', 'R_DVMPC');
outputs = generate_r_dvmpc_reference(output_root);
end
