function outputs = generate_algorithm_comparisons(p, c, r, root)
%GENERATE_ALGORITHM_COMPARISONS Create fair simulated and paper comparisons.
comparison_root = fullfile(root, 'comparisons');
data_dir = fullfile(comparison_root, 'data');
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

outputs.simulated = build_simulated_table(p.summary, c.summary);
writetable(outputs.simulated, fullfile(data_dir, ...
    'simulated_P_vs_C_same_conditions.csv'));
save_simulated_metric_figure(outputs.simulated, comparison_root);
save_overlay_figure(p, c, comparison_root, 'speed_step');
save_overlay_figure(p, c, comparison_root, 'load_torque_step');

outputs.paper_targets = build_paper_key_table();
writetable(outputs.paper_targets, fullfile(data_dir, ...
    'paper_key_targets_P_C_R.csv'));
save_paper_target_figure(outputs.paper_targets, comparison_root);

control_root = fullfile(root, 'control_group', 'comparisons');
if ~exist(fullfile(control_root, 'data'), 'dir')
    mkdir(fullfile(control_root, 'data'));
end
writetable(outputs.paper_targets(1:2, :), fullfile(control_root, 'data', ...
    'C_vs_R_paper_reference.csv'));
save_control_reference_figure(outputs.paper_targets(1:2, :), control_root);
outputs.R_DVMPC_is_simulated = r.implemented;
end

function table_out = build_simulated_table(p, c)
case_name = p.case_name;
table_out = table(case_name, ...
    c.current_rmse_A, p.current_rmse_A, ...
    c.phase_current_thd_percent, p.phase_current_thd_percent, ...
    c.torque_ripple_pp_Nm, p.torque_ripple_pp_Nm, ...
    c.paper_switching_frequency_Hz, p.paper_switching_frequency_Hz, ...
    c.mean_eval_count, p.mean_eval_count, ...
    'VariableNames', {'case_name', 'C_current_rmse_A', ...
    'P_current_rmse_A', 'C_phase_current_thd_percent', ...
    'P_phase_current_thd_percent', 'C_torque_ripple_pp_Nm', ...
    'P_torque_ripple_pp_Nm', 'C_paper_switching_frequency_Hz', ...
    'P_paper_switching_frequency_Hz', 'C_eval_count', 'P_eval_count'});
end

function save_simulated_metric_figure(t, output_root)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1080 720]);
tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
labels = strrep(t.case_name, '_', ' ');
nexttile; bar([t.C_current_rmse_A, t.P_current_rmse_A]); grid on;
set(gca, 'XTick', 1:height(t), 'XTickLabel', labels);
ylabel('Current RMSE [A]'); legend('C-DVMPC', 'P-DVMPC');
nexttile; bar([t.C_paper_switching_frequency_Hz, ...
    t.P_paper_switching_frequency_Hz]);
grid on; set(gca, 'XTick', 1:height(t), 'XTickLabel', labels);
ylabel('Switching frequency [Hz]'); legend('C-DVMPC', 'P-DVMPC');
nexttile; bar([t.C_torque_ripple_pp_Nm, t.P_torque_ripple_pp_Nm]);
grid on; set(gca, 'XTick', 1:height(t), 'XTickLabel', labels);
ylabel('Torque p-p [N m]'); legend('C-DVMPC', 'P-DVMPC');
nexttile; bar([t.C_eval_count, t.P_eval_count]); grid on;
set(gca, 'XTick', 1:height(t), 'XTickLabel', labels);
ylabel('Cost evaluations'); legend('C-DVMPC', 'P-DVMPC');
sgtitle('C-DVMPC vs P-DVMPC - identical simulation conditions');
save_figure_pair(fig, output_root, 'simulated_P_vs_C_metrics');
close(fig);
end

function save_overlay_figure(p, c, output_root, case_name)
p_logs = p.cases.(case_name).result.logs;
c_logs = c.cases.(case_name).result.logs;
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 650]);
tiledlayout(fig, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(c_logs.t, c_logs.speed_rpm, 'LineWidth', 1.0); hold on;
plot(p_logs.t, p_logs.speed_rpm, 'LineWidth', 1.0);
plot(p_logs.t, p_logs.omega_ref_rpm, '--'); grid on;
ylabel('Speed [rpm]'); legend('C', 'P', 'reference', 'Location', 'best');
title(['Same-condition comparison - ' strrep(case_name, '_', ' ')]);
nexttile; plot(c_logs.t, c_logs.iq, 'LineWidth', 0.8); hold on;
plot(p_logs.t, p_logs.iq, 'LineWidth', 0.8); grid on;
ylabel('i_q [A]'); legend('C', 'P', 'Location', 'best');
nexttile; plot(c_logs.t, c_logs.torque_e, 'LineWidth', 0.8); hold on;
plot(p_logs.t, p_logs.torque_e, 'LineWidth', 0.8); grid on;
ylabel('Torque [N m]'); xlabel('Time [s]');
legend('C', 'P', 'Location', 'best');
save_figure_pair(fig, output_root, ['simulated_P_vs_C_' case_name]);
close(fig);
end

function table_out = build_paper_key_table()
algorithm = {'C-DVMPC'; 'R-DVMPC'; 'P-DVMPC'};
fig10_thd_percent = [2.75; 2.74; 2.48];
fig23_transient_ms = [5.0; 3.9; 3.7];
cost_evaluations = [54; 24; 11];
source = repmat({'Wu 2025 paper'}, 3, 1);
table_out = table(algorithm, fig10_thd_percent, fig23_transient_ms, ...
    cost_evaluations, source);
end

function save_paper_target_figure(t, output_root)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 980 480]);
tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; bar(t.fig10_thd_percent); grid on;
set(gca, 'XTick', 1:3, 'XTickLabel', t.algorithm); ylabel('THD [%]');
title('Paper Fig. 10');
nexttile; bar(t.fig23_transient_ms); grid on;
set(gca, 'XTick', 1:3, 'XTickLabel', t.algorithm); ylabel('Time [ms]');
title('Paper Fig. 23');
nexttile; bar(t.cost_evaluations); grid on;
set(gca, 'XTick', 1:3, 'XTickLabel', t.algorithm); ylabel('Evaluations');
title('Computational burden');
sgtitle('Wu 2025 paper targets (R-DVMPC is reference only)');
save_figure_pair(fig, output_root, 'paper_targets_P_C_R');
close(fig);
end

function save_control_reference_figure(t, output_root)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 820 520]);
tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; bar(t.fig23_transient_ms); grid on;
set(gca, 'XTick', 1:2, 'XTickLabel', t.algorithm);
ylabel('Transient [ms]'); title('Wu Table IV');
nexttile; bar(t.cost_evaluations); grid on;
set(gca, 'XTick', 1:2, 'XTickLabel', t.algorithm);
ylabel('Evaluations'); title('Computational burden');
sgtitle('C-DVMPC vs R-DVMPC paper reference');
save_figure_pair(fig, output_root, 'paper_reference_C_vs_R');
close(fig);
end
