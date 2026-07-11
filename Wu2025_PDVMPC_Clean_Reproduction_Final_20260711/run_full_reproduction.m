function outputs = run_full_reproduction()
%RUN_FULL_REPRODUCTION Run paper gate, each group, and fair comparisons.
root = initialize_paths();
fprintf('\n=== Clean Wu 2025 full reproduction ===\n');

outputs.paper_gate = run_paper_full_condition_gate();
assert(outputs.paper_gate.pass, ...
    'run_full_reproduction:PaperGateFailed', ...
    'P-DVMPC paper gate must remain 46/46 after cleanup.');

outputs.P_DVMPC = run_p_dvmpc();
outputs.C_DVMPC = run_c_dvmpc();
outputs.R_DVMPC = run_r_dvmpc();
outputs.comparisons = generate_algorithm_comparisons( ...
    outputs.P_DVMPC, outputs.C_DVMPC, outputs.R_DVMPC, root);

prune_internal_gate_outputs(root);
fprintf('Clean full reproduction completed.\n');
end

function prune_internal_gate_outputs(root)
% Keep the paper gate tables while removing duplicated case-level scratch data.
results_root = fullfile(root, 'results');
generated_dirs = {'c_dvmpc', 'wu2025', 'tables', 'paper_figure_metrics'};
for k = 1:numel(generated_dirs)
    path_to_remove = fullfile(results_root, generated_dirs{k});
    if isfolder(path_to_remove)
        [removed, message] = rmdir(path_to_remove, 's');
        assert(removed, 'run_full_reproduction:CleanupFailed', '%s', message);
    end
end

mat_files = dir(fullfile(results_root, '**', '*.mat'));
for k = 1:numel(mat_files)
    delete(fullfile(mat_files(k).folder, mat_files(k).name));
end
end
