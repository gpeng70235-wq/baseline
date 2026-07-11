function filename = plot_dynamic_response(result)
%PLOT_DYNAMIC_RESPONSE Save speed/current/torque response figure.
out_dir = fullfile(result.sim.results_root, 'figures', result.case.name, result.controller);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, 'dynamic_response.png');
logs = result.logs;

fig = figure('Visible', 'off', 'Color', 'w');
subplot(3, 1, 1);
plot(logs.t, logs.speed_rpm, logs.t, logs.omega_ref_rpm, '--');
grid on; xlabel('Time [s]'); ylabel('Speed [r/min]'); legend('speed', 'speed ref');
title([result.controller ' - ' result.case.name]);

subplot(3, 1, 2);
plot(logs.t, logs.iq, logs.t, logs.iq_ref, '--');
grid on; xlabel('Time [s]'); ylabel('i_q [A]'); legend('i_q', 'i_q^*');

subplot(3, 1, 3);
plot(logs.t, logs.torque_e, logs.t, logs.load_torque, '--');
grid on; xlabel('Time [s]'); ylabel('Torque [N*m]'); legend('T_e', 'T_L');

saveas(fig, filename);
close(fig);
end
