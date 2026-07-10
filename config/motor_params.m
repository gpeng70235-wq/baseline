function motor = motor_params()
%MOTOR_PARAMS PMSM parameters from Wu et al. 2025 Table II.
motor.rated_voltage = 380;
motor.rated_current = 14.2;
motor.rated_torque = 8;
motor.rated_speed_rpm = 3000;

motor.Rs = 0.36;
motor.Ld = 1.5e-3;
motor.Lq = 1.5e-3;
motor.psi_f = 0.120;
motor.J = 0.0012;
motor.pole_pairs = 2;
motor.torque_constant_mode = 'electromagnetic';
motor.rated_table_torque_constant = motor.rated_torque / motor.rated_current;

% Not specified in the paper. Tracked in implementation_assumptions.md.
motor.B = 1e-4;
end
