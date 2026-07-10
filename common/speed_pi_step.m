function [iq_ref, pi_state] = speed_pi_step(omega_ref, omega_m, pi_state, control, Ts)
%SPEED_PI_STEP Shared speed-loop PI controller.
error_speed = omega_ref - omega_m;
pi_state.integrator = pi_state.integrator + control.speed_ki * Ts * error_speed;
pi_state.integrator = min(max(pi_state.integrator, -control.speed_integrator_limit), control.speed_integrator_limit);

iq_unsat = control.speed_kp * error_speed + pi_state.integrator;
iq_ref = min(max(iq_unsat, -control.current_limit), control.current_limit);

% Simple anti-windup by making the integrator consistent with saturation.
if iq_ref ~= iq_unsat
    pi_state.integrator = iq_ref - control.speed_kp * error_speed;
    pi_state.integrator = min(max(pi_state.integrator, -control.speed_integrator_limit), control.speed_integrator_limit);
end
end
