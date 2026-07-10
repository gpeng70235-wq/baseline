function [command, diag] = wu2025_controller(meas, refs, prev, motor, inverter, control, sim)
%WU2025_CONTROLLER Proposed DV-MPCC chain from Wu et al. 2025.
first = select_first_vector(meas, refs, prev, motor, inverter, control, sim);
candidates = generate_second_candidates(first.V1_index, first.prediction_error);
second = select_second_vector(meas, first, candidates, motor, inverter, control, sim);
g1_for_duration = first_duration_cost(first, control);
g2_for_duration = second.best_cost * duration_g2_scale(control);
duration = compute_wu_duration(g1_for_duration, g2_for_duration, ...
    sim.Ts_control, control.duration_denominator_tolerance, control);

table = voltage_vector_table(inverter);
V1_idx = first.V1_index + 1;
V2_idx = second.V2_index + 1;

command.type = 'dual_vector';
command.V1_index = first.V1_index;
command.V2_index = second.V2_index;
command.vector_index = first.V1_index;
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

diag.controller = 'wu2025';
diag.first = first;
diag.candidates = candidates;
diag.second = second;
diag.duration = duration;
diag.prediction_error_mode = first.prediction_error_mode;
diag.first_selection_mode = first.first_selection_mode;
diag.second_error_model = second.error_model;
diag.duration_g1_mode = duration_g1_mode(control);
diag.duration_formula_mode = duration_formula_mode(control);
diag.duration_g2_scale = duration_g2_scale(control);
diag.V1_index = first.V1_index;
diag.V2_index = second.V2_index;
diag.second_candidate_set = candidates.candidate_indices;
diag.d1 = duration.d1;
diag.d2 = duration.d2;
diag.T1 = duration.T1;
diag.T2 = duration.T2;
diag.switch_transition = transition.total_transition;
diag.adjacent_transition = transition.adjacent_transition;
diag.within_cycle_transition = transition.within_cycle_transition;
diag.dual_sequence_mode = transition.mode;
diag.first_stage_costs = first.first_stage_costs;
diag.first_stage_current_costs = first.current_tracking_costs;
diag.second_stage_costs = second.second_stage_costs;
diag.total_cost = first.best_cost + second.best_cost;
diag.first_stage_eval_count = first.first_stage_eval_count;
diag.second_stage_eval_count = second.second_stage_eval_count;
diag.total_eval_count = diag.first_stage_eval_count + diag.second_stage_eval_count;
end

function scale = duration_g2_scale(control)
if isfield(control, 'wu_duration_g2_scale')
    scale = control.wu_duration_g2_scale;
else
    scale = 1.0;
end
end

function duration = compute_wu_duration(g1, g2, Ts, tolerance, control)
if nargin < 5
    control = struct();
end
mode = duration_formula_mode(control);
switch lower(mode)
    case 'inverse_cost'
        duration = compute_vector_duration(g1, g2, Ts, tolerance);
    case 'direct_cost'
        duration = compute_vector_duration(g2, g1, Ts, tolerance);
        duration.g1 = g1;
        duration.g2 = g2;
        duration.duration_formula_mode = mode;
    otherwise
        error('wu2025_controller:UnknownDurationFormulaMode', ...
            'Unknown Wu duration formula mode %s.', mode);
end
end

function mode = duration_formula_mode(control)
if isfield(control, 'wu_duration_formula_mode')
    mode = control.wu_duration_formula_mode;
else
    mode = 'inverse_cost';
end
end

function g1 = first_duration_cost(first, control)
mode = duration_g1_mode(control);
switch lower(mode)
    case 'tracking_cost'
        g1 = first.best_current_tracking_cost;
    case 'total_cost'
        g1 = first.best_cost;
    otherwise
        error('wu2025_controller:UnknownDurationG1Mode', ...
            'Unknown Wu duration g1 mode %s.', mode);
end
end

function mode = duration_g1_mode(control)
if isfield(control, 'wu_duration_g1_mode')
    mode = control.wu_duration_g1_mode;
else
    mode = 'tracking_cost';
end
end
