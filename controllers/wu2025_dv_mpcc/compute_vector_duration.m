function duration = compute_vector_duration(g1, g2, Ts, tolerance)
%COMPUTE_VECTOR_DURATION Paper Eq. (8), generalized to V1/V2.
if nargin < 4 || isempty(tolerance)
    tolerance = 1e-12;
end

if any(~isfinite([g1, g2, Ts])) || Ts <= 0
    error('compute_vector_duration:InvalidInput', 'Costs and Ts must be finite, with Ts > 0.');
end
if g1 < -tolerance || g2 < -tolerance
    error('compute_vector_duration:NegativeCost', 'Duration costs must be nonnegative.');
end

g1 = max(g1, 0);
g2 = max(g2, 0);
denominator = g1 + g2;
duration.warning = '';

if denominator < tolerance
    if abs(g1) < tolerance && abs(g2) < tolerance
        T1 = 0.5 * Ts;
        T2 = 0.5 * Ts;
        duration.warning = 'g1_plus_g2_near_zero_equal_split';
    else
        error('compute_vector_duration:NearZeroDenominator', 'Duration denominator is near zero.');
    end
else
    T1 = g2 / denominator * Ts;
    T2 = g1 / denominator * Ts;
end

d1 = T1 / Ts;
d2 = T2 / Ts;

if any(~isfinite([T1, T2, d1, d2]))
    error('compute_vector_duration:NonFiniteDuration', 'Duration calculation produced NaN or Inf.');
end
if T1 < -tolerance || T2 < -tolerance
    error('compute_vector_duration:NegativeDuration', 'Duration is negative.');
end
if T1 > Ts + tolerance || T2 > Ts + tolerance
    error('compute_vector_duration:DurationOverflow', 'Duration exceeds the control period.');
end
if abs(T1 + T2 - Ts) > max(tolerance, 100 * eps(Ts))
    error('compute_vector_duration:DurationSumMismatch', 'T1 + T2 does not equal Ts.');
end

duration.d1 = d1;
duration.d2 = d2;
duration.T1 = T1;
duration.T2 = T2;
duration.denominator = denominator;
duration.g1 = g1;
duration.g2 = g2;
end
