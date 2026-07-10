function x_next = predict_current_dq(x, u_dq, omega_e, motor, Ts)
%PREDICT_CURRENT_DQ One-step PMSM current prediction.
[A, Bm, C] = pmsm_discrete_matrices(omega_e, motor, Ts);
x_next = A * x(:) + Bm * u_dq(:) + C;
end
