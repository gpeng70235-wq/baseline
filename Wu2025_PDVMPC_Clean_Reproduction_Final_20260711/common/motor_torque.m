function torque_e = motor_torque(id, iq, motor)
%MOTOR_TORQUE Electromagnetic torque for the simulation convention.
if isfield(motor, 'torque_constant_mode') && strcmpi(motor.torque_constant_mode, 'rated_table')
    torque_e = motor_torque_constant(motor) * iq;
else
    torque_e = 1.5 * motor.pole_pairs * ...
        (motor.psi_f * iq + (motor.Ld - motor.Lq) .* id .* iq);
end
end
