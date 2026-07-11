function abc = inverse_clarke_transform(alpha_beta)
%INVERSE_CLARKE_TRANSFORM Reconstruct balanced abc quantities.
alpha = alpha_beta(1);
beta = alpha_beta(2);
abc = [
    alpha;
    -0.5 * alpha + sqrt(3)/2 * beta;
    -0.5 * alpha - sqrt(3)/2 * beta
];
end
