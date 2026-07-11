function first = select_first_vector(meas, refs, prev, motor, inverter, control, sim)
%SELECT_FIRST_VECTOR Select V1 from all eight basic VVs.
Ts = sim.Ts_control;
xk = [meas.id; meas.iq];
ref = [refs.id; refs.iq];
omega_e = meas.omega_e;
theta_prediction = prediction_voltage_angle(meas, Ts, control);

table = voltage_vector_table(inverter);
[x_prediction_base, delay_mode] = first_prediction_base(xk, prev, omega_e, motor, Ts, control);

tracking_costs = zeros(1, 8);
switch_transitions = zeros(1, 8);
switching_costs = zeros(1, 8);
total_costs = zeros(1, 8);
predicted_currents = zeros(2, 8);
voltages_dq = zeros(2, 8);

for idx = 1:8
    u_dq = park_transform(table.alpha_beta(:, idx), theta_prediction);
    voltages_dq(:, idx) = u_dq;
    predicted_currents(:, idx) = predict_current_dq(x_prediction_base, u_dq, omega_e, motor, Ts);
    tracking_costs(idx) = sum(abs(ref - predicted_currents(:, idx)));
    sw = compute_switching_cost(prev.second_switching_state, table.switching_states(idx, :), control.lambda, tracking_costs(idx));
    switch_transitions(idx) = sw.switch_transition_number;
    switching_costs(idx) = sw.switching_cost;
    total_costs(idx) = sw.total_cost;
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
        error('select_first_vector:UnknownPredictionVoltageAngleMode', ...
            'Unknown prediction voltage angle mode %s.', mode);
end
end

if any(~isfinite(total_costs))
    error('select_first_vector:NonFiniteCost', 'First-stage cost contains NaN or Inf.');
end

[selection_costs, selection_mode] = first_selection_costs(tracking_costs, total_costs, control);
[best_selection_cost, best_idx] = min(selection_costs);
sorted_costs = sort(selection_costs);
if numel(sorted_costs) >= 2
    cost_margin = sorted_costs(2) - sorted_costs(1);
    second_best_cost = sorted_costs(2);
else
    cost_margin = NaN;
    second_best_cost = NaN;
end

first.V1_index = best_idx - 1;
first.predicted_current_V1 = predicted_currents(:, best_idx);
first.prediction_error_mode = prediction_error_mode(control);
first.prediction_error = make_prediction_error(first.prediction_error_mode, ...
    predicted_currents(:, best_idx), xk, x_prediction_base, prev);
first.first_stage_costs = total_costs;
first.current_tracking_costs = tracking_costs;
first.switching_costs = switching_costs;
first.switch_transitions = switch_transitions;
first.first_stage_eval_count = 8;
first.best_cost = total_costs(best_idx);
first.best_selection_cost = best_selection_cost;
first.best_current_tracking_cost = tracking_costs(best_idx);
first.second_best_cost = second_best_cost;
first.cost_margin = cost_margin;
first.first_selection_mode = selection_mode;
first.predicted_currents = predicted_currents;
first.voltages_dq = voltages_dq;
first.delay_compensated_current = x_prediction_base;
first.delay_compensation_mode = delay_mode;
first.sample_current = xk;
end

function [x_base, mode] = first_prediction_base(xk, prev, omega_e, motor, Ts, control)
if isfield(control, 'wu_delay_compensation_mode')
    mode = control.wu_delay_compensation_mode;
else
    mode = 'one_step';
end

switch lower(mode)
    case 'one_step'
        x_base = predict_current_dq(xk, prev.applied_voltage_dq, omega_e, motor, Ts);
    case 'ignored'
        x_base = xk;
    otherwise
        error('select_first_vector:UnknownDelayCompensationMode', ...
            'Unknown Wu delay compensation mode %s.', mode);
end
end

function [costs, mode] = first_selection_costs(tracking_costs, total_costs, control)
if isfield(control, 'wu_first_selection_mode')
    mode = control.wu_first_selection_mode;
else
    mode = 'total_cost';
end

switch lower(mode)
    case 'total_cost'
        costs = total_costs;
    case 'tracking_cost'
        costs = tracking_costs;
    otherwise
        error('select_first_vector:UnknownFirstSelectionMode', ...
            'Unknown Wu first selection mode %s.', mode);
end
end

function prediction_error = make_prediction_error(mode, predicted_current, sample_current, delay_compensated_current, prev)
switch lower(mode)
    case 'recorded_prediction_minus_sample'
        prediction_error = recorded_error(prev, 'predicted_current', sample_current);
    case 'recorded_first_vector_prediction_minus_sample'
        prediction_error = recorded_error(prev, 'predicted_current_first_vector', sample_current);
    case 'recorded_two_step_prediction_minus_sample'
        % Equation (9) identifies i^p with the Eq. (5) i(k+2) value.
        % This queue compares that prediction only when the matching
        % measured sample arrives two control instants later.
        prediction_error = recorded_error(prev, 'predicted_current_two_step', sample_current);
    case 'recorded_one_step_prediction_minus_sample'
        % Fig. 7 first predicts i(k+1). At the next sample this stored
        % prediction and the measured i(k+1) share the same time index.
        prediction_error = recorded_error(prev, 'predicted_current_one_step', sample_current);
    case 'v1_minus_sample'
        prediction_error = predicted_current - sample_current;
    case 'v1_minus_delay_compensated'
        prediction_error = predicted_current - delay_compensated_current;
    otherwise
        error('select_first_vector:UnknownPredictionErrorMode', ...
            'Unknown Wu prediction error mode %s.', mode);
end
end

function prediction_error = recorded_error(prev, field_name, sample_current)
if isfield(prev, field_name)
    predicted = prev.(field_name);
else
    predicted = [];
end
if numel(predicted) == 2 && all(isfinite(predicted))
    prediction_error = predicted(:) - sample_current(:);
else
    prediction_error = zeros(2, 1);
end
end

function mode = prediction_error_mode(control)
if isfield(control, 'wu_prediction_error_mode')
    mode = control.wu_prediction_error_mode;
else
    mode = 'v1_minus_sample';
end
end
