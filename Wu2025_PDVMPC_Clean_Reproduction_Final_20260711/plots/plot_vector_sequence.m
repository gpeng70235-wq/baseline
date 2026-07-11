function filename = plot_vector_sequence(result)
%PLOT_VECTOR_SEQUENCE Save selected vector and transition sequence.
out_dir = fullfile(result.sim.results_root, 'figures', result.case.name, result.controller);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, 'vector_sequence.png');
logs = result.logs;

fig = figure('Visible', 'off', 'Color', 'w');
subplot(3, 1, 1);
stairs(logs.t, logs.V1_index);
grid on; xlabel('Time [s]'); ylabel('V1 index');
title([result.controller ' - ' result.case.name ' - V1']);

subplot(3, 1, 2);
stairs(logs.t, logs.V2_index);
grid on; xlabel('Time [s]'); ylabel('V2 index');
title('V2');

subplot(3, 1, 3);
stairs(logs.t, logs.switch_transition);
grid on; xlabel('Time [s]'); ylabel('Switch transitions');
title('Switch transition sequence');

saveas(fig, filename);
close(fig);
end
