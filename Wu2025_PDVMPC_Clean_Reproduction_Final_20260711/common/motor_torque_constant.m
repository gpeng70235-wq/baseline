function kt = motor_torque_constant(motor)
%MOTOR_TORQUE_CONSTANT Torque-current conversion used by the mechanical loop.
if isfield(motor, 'torque_constant_mode') && strcmpi(motor.torque_constant_mode, 'rated_table')
    kt = motor.rated_table_torque_constant;
else
    kt = 1.5 * motor.pole_pairs * motor.psi_f;
end
end
