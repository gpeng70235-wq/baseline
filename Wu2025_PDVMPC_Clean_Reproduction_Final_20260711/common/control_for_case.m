function case_control = control_for_case(control, case_cfg, motor)
%CONTROL_FOR_CASE Apply the existing load-based current-limit policy per case.
case_control = control;
if isfield(case_cfg.load_profile, 'values')
    load_values = case_cfg.load_profile.values;
else
    load_values = [case_cfg.load_profile.initial_torque, case_cfg.load_profile.final_torque];
end
peak_load = max(abs(load_values));
required_limit = 1.2 * peak_load / motor_torque_constant(motor);
case_control.current_limit = max(control.current_limit, required_limit);
case_control.speed_integrator_limit = case_control.current_limit;
end
