function [state_next, deriv] = ipmsm_model(state, voltage_dq, load_torque, motor, dt)
%IPMSM_MODEL One Euler integration step of the PMSM plant.
id = state.id;
iq = state.iq;
omega_m = state.omega_m;
omega_e = motor.pole_pairs * omega_m;

ud = voltage_dq(1);
uq = voltage_dq(2);

did = (-motor.Rs / motor.Ld) * id + omega_e * motor.Lq / motor.Ld * iq + ud / motor.Ld;
diq = -omega_e * motor.Ld / motor.Lq * id - (motor.Rs / motor.Lq) * iq + uq / motor.Lq - omega_e * motor.psi_f / motor.Lq;
torque_e = motor_torque(id, iq, motor);
domega_m = (torque_e - load_torque - motor.B * omega_m) / motor.J;

state_next = state;
state_next.id = id + dt * did;
state_next.iq = iq + dt * diq;
state_next.omega_m = omega_m + dt * domega_m;
state_next.theta_m = wrap_to_2pi_local(state.theta_m + dt * state_next.omega_m);
state_next.theta_e = wrap_to_2pi_local(motor.pole_pairs * state_next.theta_m);
state_next.torque_e = motor_torque(state_next.id, state_next.iq, motor);

deriv.did = did;
deriv.diq = diq;
deriv.domega_m = domega_m;
deriv.torque_e = torque_e;
end

function x = wrap_to_2pi_local(x)
x = mod(x, 2*pi);
end
