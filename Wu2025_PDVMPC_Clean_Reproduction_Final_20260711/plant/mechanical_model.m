function [omega_next, torque_e, domega] = mechanical_model(id, iq, omega_m, load_torque, motor, dt)
%MECHANICAL_MODEL Mechanical subsystem update.
torque_e = motor_torque(id, iq, motor);
domega = (torque_e - load_torque - motor.B * omega_m) / motor.J;
omega_next = omega_m + dt * domega;
end
