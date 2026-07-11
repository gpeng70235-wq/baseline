function outputs = generate_r_dvmpc_reference(output_root)
%GENERATE_R_DVMPC_REFERENCE Export Wu-paper R-DVMPC data without simulation.
data_dir = fullfile(output_root, 'data');
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

outputs.implemented = false;
outputs.status = 'Wu paper reference only; no verified PMSM R-DVMPC model.';
outputs.summary = table(2.74, 3.9, 24, ...
    'VariableNames', {'paper_phase_current_thd_percent', ...
    'paper_transient_time_ms', 'paper_eval_count'});
writetable(outputs.summary, fullfile(data_dir, 'paper_reference_summary.csv'));

parameters = {'Rs';'Rs';'Rs';'Ls';'Ls';'Ls';'psi_f';'psi_f';'psi_f'};
scale = [0.5;1;1.5;0.5;1;1.5;0.5;1;1.5];
values = [39 0.99 1.50; 34 0.92 1.39; 30 1.10 1.63; ...
    27 2.13 1.88; 26 1.22 1.04; 30 1.13 1.04; ...
    27 1.17 1.30; 25 1.23 1.02; 26 1.23 1.04];
outputs.tableiii = table(parameters, scale, values(:, 1), values(:, 2), ...
    values(:, 3), 'VariableNames', {'parameter', 'scale', ...
    'paper_speed_pp_rpm', 'paper_id_pp_A', 'paper_iq_pp_A'});
writetable(outputs.tableiii, fullfile(data_dir, ...
    'paper_reference_tableIII.csv'));

save_summary_figure(outputs.summary, output_root);
save_robustness_figures(outputs.tableiii, output_root);
write_status(output_root);
end

function save_summary_figure(summary, output_root)
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 960 480]);
tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; bar(summary.paper_phase_current_thd_percent); grid on;
set(gca, 'XTickLabel', {'R-DVMPC'}); ylabel('THD [%]'); title('Paper Fig. 10');
nexttile; bar(summary.paper_transient_time_ms); grid on;
set(gca, 'XTickLabel', {'R-DVMPC'}); ylabel('Time [ms]'); title('Paper Fig. 23');
nexttile; bar(summary.paper_eval_count); grid on;
set(gca, 'XTickLabel', {'R-DVMPC'}); ylabel('Evaluations'); title('Paper Fig. 13');
sgtitle('R-DVMPC - Wu paper reference only (not simulated)');
save_figure_pair(fig, output_root, 'paper_reference_R_summary');
close(fig);
end

function save_robustness_figures(tableiii, output_root)
parameters = {'Rs', 'Ls', 'psi_f'};
for index = 1:numel(parameters)
    mask = strcmp(tableiii.parameter, parameters{index});
    rows = tableiii(mask, :);
    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 940 520]);
    tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
    nexttile; plot(rows.scale, rows.paper_speed_pp_rpm, '-o', 'LineWidth', 1.2);
    grid on; xlabel('Scale'); ylabel('Speed p-p [rpm]');
    nexttile; plot(rows.scale, rows.paper_id_pp_A, '-o', 'LineWidth', 1.2);
    grid on; xlabel('Scale'); ylabel('i_d p-p [A]');
    nexttile; plot(rows.scale, rows.paper_iq_pp_A, '-o', 'LineWidth', 1.2);
    grid on; xlabel('Scale'); ylabel('i_q p-p [A]');
    sgtitle(['R-DVMPC ' parameters{index} ...
        ' - Wu Table III reference only']);
    save_figure_pair(fig, output_root, ...
        ['paper_reference_R_robustness_' parameters{index}]);
    close(fig);
end
end

function write_status(output_root)
filename = fullfile(output_root, 'STATUS.md');
fid = fopen(filename, 'w');
if fid < 0
    error('generate_r_dvmpc_reference:FileOpenFailed', ...
        'Could not write R-DVMPC status.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, '# R-DVMPC status\n\n');
fprintf(fid, 'This folder contains Wu 2025 paper reference data only.\n\n');
fprintf(fid, 'A verified PMSM implementation of the model-free method from ');
fprintf(fid, 'reference [26] was not available in the validated Iter34 code. ');
fprintf(fid, 'No paper value in this folder is presented as a simulation result.\n');
end
