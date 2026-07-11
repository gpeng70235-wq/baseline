function comparison = compare_controllers(conventional_metrics, wu_metrics, case_cfg, sim)
%COMPARE_CONTROLLERS Save a one-row comparison table for a case.
comparison.case_name = case_cfg.name;
comparison.current_rmse_delta_A = wu_metrics.current_rmse_A - conventional_metrics.current_rmse_A;
comparison.thd_delta_percent = wu_metrics.phase_current_thd_percent - conventional_metrics.phase_current_thd_percent;
comparison.torque_ripple_delta_Nm = wu_metrics.torque_ripple_peak_to_peak_Nm - conventional_metrics.torque_ripple_peak_to_peak_Nm;
comparison.switching_frequency_delta_Hz = wu_metrics.average_leg_switching_frequency_Hz - conventional_metrics.average_leg_switching_frequency_Hz;
comparison.execution_time_delta_s = wu_metrics.mean_controller_time_s - conventional_metrics.mean_controller_time_s;

out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, [case_cfg.name '_comparison.csv']);
fid = fopen(filename, 'w');
if fid < 0
    error('compare_controllers:FileOpenFailed', 'Could not write comparison CSV.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'metric,conventional,wu2025,wu_minus_conventional\n');
write_row(fid, 'current_rmse_A', conventional_metrics.current_rmse_A, wu_metrics.current_rmse_A);
write_row(fid, 'phase_current_thd_percent', conventional_metrics.phase_current_thd_percent, wu_metrics.phase_current_thd_percent);
write_row(fid, 'torque_ripple_peak_to_peak_Nm', conventional_metrics.torque_ripple_peak_to_peak_Nm, wu_metrics.torque_ripple_peak_to_peak_Nm);
write_row(fid, 'average_leg_switching_frequency_Hz', conventional_metrics.average_leg_switching_frequency_Hz, wu_metrics.average_leg_switching_frequency_Hz);
write_row(fid, 'mean_controller_time_s', conventional_metrics.mean_controller_time_s, wu_metrics.mean_controller_time_s);
end

function write_row(fid, name, conventional_value, wu_value)
fprintf(fid, '%s,%.12g,%.12g,%.12g\n', name, conventional_value, wu_value, wu_value - conventional_value);
end
