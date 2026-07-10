function filename = plot_duty_ratio(result)
%PLOT_DUTY_RATIO Save d1/d2 duty traces.
out_dir = fullfile(result.sim.results_root, 'figures', result.case.name, result.controller);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, 'duty_ratio.png');
logs = result.logs;

fig = figure('Visible', 'off', 'Color', 'w');
plot(logs.t, logs.d1, logs.t, logs.d2);
grid on; xlabel('Time [s]'); ylabel('Duty ratio');
legend('d_1', 'd_2');
title([result.controller ' - ' result.case.name ' - duty ratio']);
saveas(fig, filename);
close(fig);
end
