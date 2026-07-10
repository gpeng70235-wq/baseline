function iq = torque_to_iq(torque, motor)
%TORQUE_TO_IQ Convert load torque to q-axis current for initialization.
iq = torque / motor_torque_constant(motor);
end
