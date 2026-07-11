function [A, Bm, C] = pmsm_discrete_matrices(omega_e, motor, Ts)
%PMSM_DISCRETE_MATRICES Euler discretization of paper Eq. (3)-(4).
A = [
    1 - Ts * motor.Rs / motor.Ld, Ts * omega_e * motor.Lq / motor.Ld;
   -Ts * omega_e * motor.Ld / motor.Lq, 1 - Ts * motor.Rs / motor.Lq
];
Bm = [
    Ts / motor.Ld, 0;
    0, Ts / motor.Lq
];
C = [
    0;
   -Ts * omega_e * motor.psi_f / motor.Lq
];
end
