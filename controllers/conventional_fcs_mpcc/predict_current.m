function predicted = predict_current(x, u_dq, omega_e, motor, Ts)
%PREDICT_CURRENT Conventional MPCC current prediction wrapper.
predicted = predict_current_dq(x, u_dq, omega_e, motor, Ts);
end
