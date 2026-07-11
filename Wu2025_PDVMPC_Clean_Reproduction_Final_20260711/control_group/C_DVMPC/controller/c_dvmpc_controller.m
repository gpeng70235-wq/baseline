function [command, diag] = c_dvmpc_controller(meas, refs, prev, motor, inverter, control, sim)
%C_DVMPC_CONTROLLER Conventional double-vector MPC traversal baseline.
%
% This reproduces the paper-level C-DVMPC computational burden: C(8,2)-1 =
% 27 switching-state combinations and 54 single-vector cost evaluations per
% cycle. The excluded pair is u0-u7 because both are zero voltage states.

Ts = sim.Ts_control;
xk = [meas.id; meas.iq];
ref = [refs.id; refs.iq];
omega_e = meas.omega_e;
table = voltage_vector_table(inverter);
theta_prediction = prediction_voltage_angle(meas, Ts, control);

xk1 = predict_current_dq(xk, prev.applied_voltage_dq, omega_e, motor, Ts);
pairs = make_switching_state_pairs();
n_pairs = size(pairs, 1);

pair_scores = zeros(1, n_pairs);
synthetic_costs = zeros(1, n_pairs);
g1_values = zeros(1, n_pairs);
g2_values = zeros(1, n_pairs);
d1_values = zeros(1, n_pairs);
d2_values = zeros(1, n_pairs);
predicted_currents = zeros(2, n_pairs);

for p = 1:n_pairs
    idx1 = pairs(p, 1) + 1;
    idx2 = pairs(p, 2) + 1;
    u1 = park_transform(table.alpha_beta(:, idx1), theta_prediction);
    u2 = park_transform(table.alpha_beta(:, idx2), theta_prediction);

    x1 = predict_current_dq(xk1, u1, omega_e, motor, Ts);
    x2 = predict_current_dq(xk1, u2, omega_e, motor, Ts);
    g1 = sum(abs(ref - x1));
    g2 = sum(abs(ref - x2));
    duration = compute_vector_duration(g1, g2, Ts, control.duration_denominator_tolerance);

    u_eq = duration.d1 * u1 + duration.d2 * u2;
    x_eq = predict_current_dq(xk1, u_eq, omega_e, motor, Ts);

    synthetic_cost = sum(abs(ref - x_eq));

    g1_values(p) = g1;
    g2_values(p) = g2;
    d1_values(p) = duration.d1;
    d2_values(p) = duration.d2;
    predicted_currents(:, p) = x_eq;
    synthetic_costs(p) = synthetic_cost;
    pair_scores(p) = score_c_dvmpc_pair(g1, g2, synthetic_cost, duration, control);
end

if any(~isfinite(pair_scores))
    error('c_dvmpc_controller:NonFiniteCost', 'C-DVMPC pair cost contains NaN or Inf.');
end

[best_score, best_pair_idx] = min(pair_scores);
best_cost = synthetic_costs(best_pair_idx);
raw_V1_index = pairs(best_pair_idx, 1);
raw_V2_index = pairs(best_pair_idx, 2);
ordered = order_selected_pair(raw_V1_index, raw_V2_index, ...
    g1_values(best_pair_idx), g2_values(best_pair_idx), control);
V1_index = ordered.V1_index;
V2_index = ordered.V2_index;
duration = compute_vector_duration(ordered.g1, ordered.g2, ...
    Ts, control.duration_denominator_tolerance);

V1_idx = V1_index + 1;
V2_idx = V2_index + 1;
command.type = 'dual_vector';
command.V1_index = V1_index;
command.V2_index = V2_index;
command.vector_index = V1_index;
command.d1 = duration.d1;
command.d2 = duration.d2;
command.T1 = duration.T1;
command.T2 = duration.T2;
command.V1_voltage_alpha_beta = table.alpha_beta(:, V1_idx);
command.V2_voltage_alpha_beta = table.alpha_beta(:, V2_idx);
command.voltage_alpha_beta = duration.d1 * table.alpha_beta(:, V1_idx) + ...
    duration.d2 * table.alpha_beta(:, V2_idx);
command.voltage_dq = park_transform(command.voltage_alpha_beta, meas.theta_e);
command.V1_switching_state = table.switching_states(V1_idx, :);
command.V2_switching_state = table.switching_states(V2_idx, :);
transition = dual_sequence_transition(prev.second_switching_state, ...
    command.V1_switching_state, command.V2_switching_state, sim);
command.switching_state = transition.final_switching_state;

diag.controller = 'c_dvmpc';
diag.pairs = pairs;
diag.pair_costs = pair_scores;
diag.synthetic_costs = synthetic_costs;
diag.g1_values = g1_values;
diag.g2_values = g2_values;
diag.d1_values = d1_values;
diag.d2_values = d2_values;
diag.predicted_currents = predicted_currents;
diag.best_pair_index = best_pair_idx;
diag.raw_V1_index = raw_V1_index;
diag.raw_V2_index = raw_V2_index;
diag.order_mode = ordered.order_mode;
diag.selection_mode = c_dvmpc_selection_mode(control);
diag.best_score = best_score;
diag.best_cost = best_cost;
diag.duration = duration;
diag.V1_index = V1_index;
diag.V2_index = V2_index;
diag.d1 = duration.d1;
diag.d2 = duration.d2;
diag.T1 = duration.T1;
diag.T2 = duration.T2;
diag.switch_transition = transition.total_transition;
diag.adjacent_transition = transition.adjacent_transition;
diag.within_cycle_transition = transition.within_cycle_transition;
diag.dual_sequence_mode = transition.mode;
diag.first_stage_eval_count = n_pairs;
diag.second_stage_eval_count = n_pairs;
diag.total_eval_count = 2 * n_pairs;
diag.first_stage_costs = first_vector_cost_summary(0:7, xk1, ref, meas, motor, Ts, table);
diag.second_stage_costs = [min(pair_scores), mean(pair_scores), max(pair_scores)];
diag.total_cost = best_cost;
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
        error('c_dvmpc_controller:UnknownPredictionVoltageAngleMode', ...
            'Unknown prediction voltage angle mode %s.', mode);
end
end

function score = score_c_dvmpc_pair(g1, g2, synthetic_cost, duration, control)
mode = c_dvmpc_selection_mode(control);
switch lower(mode)
    case 'synthesized_cost'
        score = synthetic_cost;
    case 'sum_individual_costs'
        score = g1 + g2;
    case 'duration_weighted_individual_costs'
        score = duration.d1 * g1 + duration.d2 * g2;
    case 'worst_individual_cost'
        score = max(g1, g2);
    case 'first_vector_priority'
        score = g1 + 1e-6 * g2;
    case 'second_vector_priority'
        score = g2 + 1e-6 * g1;
    otherwise
        error('c_dvmpc_controller:UnknownSelectionMode', ...
            'Unknown C-DVMPC selection mode %s.', mode);
end
end

function mode = c_dvmpc_selection_mode(control)
if isfield(control, 'c_dvmpc_selection_mode')
    mode = control.c_dvmpc_selection_mode;
else
    mode = 'synthesized_cost';
end
end

function ordered = order_selected_pair(v1, v2, g1, g2, control)
if isfield(control, 'c_dvmpc_order_mode')
    mode = control.c_dvmpc_order_mode;
else
    mode = 'enumerated';
end

switch lower(mode)
    case 'enumerated'
        ordered.V1_index = v1;
        ordered.V2_index = v2;
        ordered.g1 = g1;
        ordered.g2 = g2;
    case 'reverse'
        ordered.V1_index = v2;
        ordered.V2_index = v1;
        ordered.g1 = g2;
        ordered.g2 = g1;
    case 'lower_cost_first'
        if g1 <= g2
            ordered.V1_index = v1;
            ordered.V2_index = v2;
            ordered.g1 = g1;
            ordered.g2 = g2;
        else
            ordered.V1_index = v2;
            ordered.V2_index = v1;
            ordered.g1 = g2;
            ordered.g2 = g1;
        end
    case 'higher_cost_first'
        if g1 >= g2
            ordered.V1_index = v1;
            ordered.V2_index = v2;
            ordered.g1 = g1;
            ordered.g2 = g2;
        else
            ordered.V1_index = v2;
            ordered.V2_index = v1;
            ordered.g1 = g2;
            ordered.g2 = g1;
        end
    otherwise
        error('c_dvmpc_controller:UnknownOrderMode', ...
            'Unknown C-DVMPC order mode %s.', mode);
end
ordered.order_mode = mode;
end

function pairs = make_switching_state_pairs()
pairs = zeros(nchoosek(8, 2) - 1, 2);
r = 0;
for a = 0:7
    for b = (a + 1):7
        if a == 0 && b == 7
            continue;
        end
        r = r + 1;
        pairs(r, :) = [a, b];
    end
end
pairs = pairs(1:r, :);
assert(size(pairs, 1) == 27, 'c_dvmpc_controller:PairCount', ...
    'C-DVMPC pair count must be 27.');
end

function costs = first_vector_cost_summary(candidate_indices, xk1, ref, meas, motor, Ts, table)
costs = NaN(1, 8);
for k = 1:numel(candidate_indices)
    idx = candidate_indices(k) + 1;
    u_dq = park_transform(table.alpha_beta(:, idx), meas.theta_e);
    x_pred = predict_current_dq(xk1, u_dq, meas.omega_e, motor, Ts);
    costs(idx) = sum(abs(ref - x_pred));
end
end
