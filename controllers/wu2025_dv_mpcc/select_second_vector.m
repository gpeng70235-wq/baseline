function second = select_second_vector(meas, first, candidates, motor, inverter, control, sim)
%SELECT_SECOND_VECTOR Select V2 from the three Wu 2025 candidates.
Ts = sim.Ts_control;
omega_e = meas.omega_e;
table = voltage_vector_table(inverter);
theta_prediction = prediction_voltage_angle(meas, Ts, control);

candidate_indices = candidates.candidate_indices;
second_costs = zeros(1, numel(candidate_indices));
predicted_errors = zeros(2, numel(candidate_indices));
voltages_dq = zeros(2, numel(candidate_indices));

error_input = -first.prediction_error(:);
model = second_error_model(control);
u1_dq = first.voltages_dq(:, first.V1_index + 1);
for k = 1:numel(candidate_indices)
    idx = candidate_indices(k) + 1;
    u_dq = park_transform(table.alpha_beta(:, idx), theta_prediction);
    voltages_dq(:, k) = u_dq;
    predicted_errors(:, k) = predict_error_state(error_input, u_dq, u1_dq, omega_e, motor, Ts, model);
    second_costs(k) = sum(abs(predicted_errors(:, k)));
end

function theta = prediction_voltage_angle(meas, Ts, control)
if isfield(control, 'prediction_voltage_angle_mode')
    mode = control.prediction_voltage_angle_mode;
else
    mode = 'current';
end

switch lower(mode)
    case 'current'
        theta = meas.theta_e;
    case 'one_step_ahead'
        theta = meas.theta_e + meas.omega_e * Ts;
    case 'half_step_ahead'
        theta = meas.theta_e + 0.5 * meas.omega_e * Ts;
    case 'two_step_ahead'
        theta = meas.theta_e + 2.0 * meas.omega_e * Ts;
    otherwise
        error('select_second_vector:UnknownPredictionVoltageAngleMode', ...
            'Unknown prediction voltage angle mode %s.', mode);
end
end

if any(~isfinite(second_costs))
    error('select_second_vector:NonFiniteCost', 'Second-stage cost contains NaN or Inf.');
end

[best_cost, local_idx] = min(second_costs);
V2_index = candidate_indices(local_idx);

second.V2_index = V2_index;
second.second_stage_costs = second_costs;
second.second_stage_eval_count = numel(candidate_indices);
second.best_cost = best_cost;
second.predicted_errors = predicted_errors;
second.selected_predicted_error = predicted_errors(:, local_idx);
second.voltages_dq = voltages_dq;
second.local_candidate_position = local_idx;
second.error_model = model;
end

function x_next = predict_error_state(error_input, u2_dq, u1_dq, omega_e, motor, Ts, model)
[A, Bm, C] = pmsm_discrete_matrices(omega_e, motor, Ts);
switch lower(model)
    case 'affine_c'
        x_next = A * error_input(:) + Bm * u2_dq(:) + C;
    case 'no_affine_c'
        x_next = A * error_input(:) + Bm * u2_dq(:);
    case 'delta_voltage_no_c'
        x_next = A * error_input(:) + Bm * (u2_dq(:) - u1_dq(:));
    case 'delta_voltage_with_c'
        x_next = A * error_input(:) + Bm * (u2_dq(:) - u1_dq(:)) + C;
    otherwise
        error('select_second_vector:UnknownErrorModel', ...
            'Unknown Wu second error model %s.', model);
end
end

function mode = second_error_model(control)
if isfield(control, 'wu_second_error_model')
    mode = control.wu_second_error_model;
else
    mode = 'affine_c';
end
end
