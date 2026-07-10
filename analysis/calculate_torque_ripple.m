function out = calculate_torque_ripple(torque)
%CALCULATE_TORQUE_RIPPLE Basic torque ripple metrics.
torque = torque(:);
torque = torque(isfinite(torque));
if isempty(torque)
    out.std_percent = NaN;
    out.peak_to_peak_Nm = NaN;
    return;
end
mean_abs = abs(mean(torque));
out.peak_to_peak_Nm = max(torque) - min(torque);
if mean_abs <= eps
    out.std_percent = NaN;
else
    out.std_percent = 100 * std(torque) / mean_abs;
end
end
