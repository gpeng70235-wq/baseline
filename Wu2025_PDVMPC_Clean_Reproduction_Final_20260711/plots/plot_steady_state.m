function filename = plot_steady_state(result)
%PLOT_STEADY_STATE Save basic current/speed/torque plots.
out_dir = fullfile(result.sim.results_root, 'figures', result.case.name, result.controller);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, 'steady_state.png');

logs = result.logs;
fig = figure('Visible', 'off', 'Color', 'w');
subplot(3, 1, 1);
plot(logs.t, logs.id, logs.t, logs.id_ref, '--');
grid on; xlabel('Time [s]'); ylabel('i_d [A]'); legend('i_d', 'i_d^*');
title([result.controller ' - ' result.case.name ' - d-axis current']);

subplot(3, 1, 2);
plot(logs.t, logs.iq, logs.t, logs.iq_ref, '--');
grid on; xlabel('Time [s]'); ylabel('i_q [A]'); legend('i_q', 'i_q^*');
title('q-axis current');

subplot(3, 1, 3);
plot(logs.t, logs.speed_rpm, logs.t, logs.omega_ref_rpm, '--');
grid on; xlabel('Time [s]'); ylabel('Speed [r/min]'); legend('speed', 'speed ref');
title('Speed tracking');

saveas(fig, filename);
close(fig);
end
