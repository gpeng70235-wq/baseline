function [iq_ref, pi_state] = speed_pi_step(omega_ref, omega_m, pi_state, control, Ts)
%SPEED_PI_STEP Shared speed-loop PI controller.
error_speed = omega_ref - omega_m;
previous_integrator = pi_state.integrator;
candidate_integrator = previous_integrator + control.speed_ki * Ts * error_speed;
candidate_integrator = min(max(candidate_integrator, -control.speed_integrator_limit), control.speed_integrator_limit);

iq_unsat = control.speed_kp * error_speed + candidate_integrator;
if isfield(control, 'iq_ref_min')
    iq_min = control.iq_ref_min;
else
    iq_min = -control.current_limit;
end
iq_ref = min(max(iq_unsat, iq_min), control.current_limit);

if isfield(control, 'speed_anti_windup_mode')
    mode = control.speed_anti_windup_mode;
else
    mode = 'tracking';
end

switch lower(mode)
    case 'tracking'
        pi_state.integrator = candidate_integrator;
        if iq_ref ~= iq_unsat
            pi_state.integrator = iq_ref - control.speed_kp * error_speed;
            pi_state.integrator = min(max(pi_state.integrator, ...
                -control.speed_integrator_limit), control.speed_integrator_limit);
        end
    case 'conditional'
        pushes_upper = iq_unsat > control.current_limit && error_speed > 0;
        pushes_lower = iq_unsat < iq_min && error_speed < 0;
        if pushes_upper || pushes_lower
            pi_state.integrator = previous_integrator;
            iq_unsat = control.speed_kp * error_speed + pi_state.integrator;
            iq_ref = min(max(iq_unsat, iq_min), control.current_limit);
        else
            pi_state.integrator = candidate_integrator;
        end
    case 'integrator_clamp'
        pi_state.integrator = candidate_integrator;
    case 'relaxed_tracking'
        if isfield(control, 'speed_anti_windup_tracking_fraction')
            fraction = control.speed_anti_windup_tracking_fraction;
        else
            fraction = 1.0;
        end
        if ~isscalar(fraction) || ~isfinite(fraction) || fraction < 0 || fraction > 1
            error('speed_pi_step:InvalidTrackingFraction', ...
                'Anti-windup tracking fraction must be in [0, 1].');
        end
        pi_state.integrator = candidate_integrator;
        if iq_ref ~= iq_unsat
            tracking_integrator = iq_ref - control.speed_kp * error_speed;
            pi_state.integrator = candidate_integrator + ...
                fraction * (tracking_integrator - candidate_integrator);
            pi_state.integrator = min(max(pi_state.integrator, ...
                -control.speed_integrator_limit), control.speed_integrator_limit);
        end
    otherwise
        error('speed_pi_step:UnknownAntiWindupMode', ...
            'Unknown speed anti-windup mode %s.', mode);
end
end
