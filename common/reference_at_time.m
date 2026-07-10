function [omega_ref, omega_ref_rpm, load_torque] = reference_at_time(case_cfg, t)
%REFERENCE_AT_TIME Return speed reference and load torque at time t.
if isfield(case_cfg.speed_profile, 'times') && isfield(case_cfg.speed_profile, 'values_rpm')
    omega_ref_rpm = piecewise_value(case_cfg.speed_profile.times, case_cfg.speed_profile.values_rpm, t);
elseif t < case_cfg.speed_profile.step_time
    omega_ref_rpm = case_cfg.speed_profile.initial_rpm;
else
    omega_ref_rpm = case_cfg.speed_profile.final_rpm;
end

if isfield(case_cfg.load_profile, 'times') && isfield(case_cfg.load_profile, 'values')
    load_torque = piecewise_value(case_cfg.load_profile.times, case_cfg.load_profile.values, t);
elseif t < case_cfg.load_profile.step_time
    load_torque = case_cfg.load_profile.initial_torque;
else
    load_torque = case_cfg.load_profile.final_torque;
end

omega_ref = omega_ref_rpm * 2*pi / 60;
end

function value = piecewise_value(times, values, t)
idx = find(t >= times, 1, 'last');
if isempty(idx)
    idx = 1;
end
value = values(idx);
end
