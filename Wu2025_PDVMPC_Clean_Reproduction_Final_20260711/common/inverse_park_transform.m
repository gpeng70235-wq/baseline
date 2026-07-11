function alpha_beta = inverse_park_transform(dq, theta_e)
%INVERSE_PARK_TRANSFORM Rotating d-q to stationary alpha-beta.
d = dq(1);
q = dq(2);
c = cos(theta_e);
s = sin(theta_e);
alpha_beta = [
    c * d - s * q;
    s * d + c * q
];
end
