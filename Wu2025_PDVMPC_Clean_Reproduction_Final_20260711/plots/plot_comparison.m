function filename = plot_comparison(conventional_result, wu_result)
%PLOT_COMPARISON Save concise controller comparison figure.
case_name = conventional_result.case.name;
out_dir = fullfile(conventional_result.sim.results_root, 'figures', case_name);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, 'controller_comparison.png');

c = conventional_result.logs;
w = wu_result.logs;
fig = figure('Visible', 'off', 'Color', 'w');
subplot(3, 1, 1);
plot(c.t, c.iq, w.t, w.iq);
grid on; xlabel('Time [s]'); ylabel('i_q [A]'); legend('Conventional', 'Wu 2025');
title([case_name ' - q-axis current']);

subplot(3, 1, 2);
plot(c.t, c.torque_e, w.t, w.torque_e);
grid on; xlabel('Time [s]'); ylabel('Torque [N*m]'); legend('Conventional', 'Wu 2025');

subplot(3, 1, 3);
plot(c.t, c.speed_rpm, w.t, w.speed_rpm, c.t, c.omega_ref_rpm, '--');
grid on; xlabel('Time [s]'); ylabel('Speed [r/min]'); legend('Conventional', 'Wu 2025', 'Reference');

saveas(fig, filename);
close(fig);
end
