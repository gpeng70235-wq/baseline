function u_dq = vector_voltage_dq(vector_index, theta_e, inverter)
%VECTOR_VOLTAGE_DQ Convert a paper vector index u0..u7 to d-q voltage.
table = voltage_vector_table(inverter);
idx = vector_index + 1;
if idx < 1 || idx > 8 || idx ~= round(idx)
    error('vector_voltage_dq:IndexOutOfRange', 'Vector index must be an integer from 0 to 7.');
end
u_dq = park_transform(table.alpha_beta(:, idx), theta_e);
end
