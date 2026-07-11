function report = run_wu2025_core_audit()
%RUN_WU2025_CORE_AUDIT Verify and save the paper-core configuration audit.
initialize_paths();
report = validate_wu2025_core_config(control_params(), simulation_params());

out_dir = fullfile(simulation_params().results_root, 'paper_figure_metrics');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(report.table, fullfile(out_dir, 'wu2025_core_audit.csv'));
disp(report.table);
fprintf('Wu 2025 paper-core audit: %d/%d requirements passed.\n', ...
    sum(report.table.pass), report.requirement_count);
end
