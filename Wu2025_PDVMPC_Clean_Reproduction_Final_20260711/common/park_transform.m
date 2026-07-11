function dq = park_transform(alpha_beta, theta_e)
%PARK_TRANSFORM Stationary alpha-beta to rotating d-q.
alpha = alpha_beta(1);
beta = alpha_beta(2);
c = cos(theta_e);
s = sin(theta_e);
dq = [
    c * alpha + s * beta;
   -s * alpha + c * beta
];
end
