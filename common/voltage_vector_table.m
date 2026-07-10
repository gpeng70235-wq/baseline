function table = voltage_vector_table(inverter)
%VOLTAGE_VECTOR_TABLE Basic 2L-VSI voltage vectors from paper Eq. (1).
if nargin < 1 || isempty(inverter)
    inverter = inverter_params();
end

states = switching_state_table();
vectors = zeros(2, 8);
for k = 1:8
    sa = states(k, 1);
    sb = states(k, 2);
    sc = states(k, 3);
    complex_v = (2/3) * inverter.Vdc * ...
        (sa + exp(1i * 2*pi/3) * sb + exp(1i * 4*pi/3) * sc);
    vectors(:, k) = [real(complex_v); imag(complex_v)];
end

table.paper_indices = 0:7;
table.switching_states = states;
table.alpha_beta = vectors;
end
