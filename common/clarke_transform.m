function alpha_beta = clarke_transform(abc)
%CLARKE_TRANSFORM Amplitude-invariant Clarke transform.
abc = abc(:);
alpha_beta = (2/3) * [
    1, -0.5, -0.5;
    0, sqrt(3)/2, -sqrt(3)/2
] * abc;
end
