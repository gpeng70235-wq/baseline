function result = simulate_case(case_cfg, controller_name, motor, inverter, control, sim)
%SIMULATE_CASE Run one case for one controller.
if nargin < 3 || isempty(motor), motor = motor_params(); end
if nargin < 4 || isempty(inverter), inverter = inverter_params(); end
if nargin < 5 || isempty(control), control = control_params(); end
if nargin < 6 || isempty(sim), sim = simulation_params(); end

controller_name = lower(char(controller_name));
if ~strcmp(controller_name, 'conventional') && ~strcmp(controller_name, 'wu2025') && ~strcmp(controller_name, 'c_dvmpc')
    error('simulate_case:UnknownController', 'controller_name must be conventional, c_dvmpc, or wu2025.');
end

Ts = sim.Ts_control;
n_steps = floor(case_cfg.t_end / Ts) + 1;

state.id = case_cfg.initial_id;
state.iq = case_cfg.initial_iq;
state.omega_m = case_cfg.initial_speed_rpm * 2*pi / 60;
state.theta_m = 0;
state.theta_e = 0;
state.torque_e = motor_torque(state.id, state.iq, motor);

torque_constant = motor_torque_constant(motor);
pi_state.integrator = case_cfg.load_profile.initial_torque / torque_constant;
pi_state.integrator = min(max(pi_state.integrator, -control.current_limit), control.current_limit);

prev.second_switching_state = control.initial_previous_switching_state;
prev.applied_voltage_alpha_beta = [0; 0];
prev.applied_voltage_dq = control.initial_previous_voltage_dq;
prev.vector_index = control.initial_previous_vector_index;

logs = preallocate_logs(n_steps);

for k = 1:n_steps
    t = (k - 1) * Ts;
    prev.applied_voltage_dq = park_transform(prev.applied_voltage_alpha_beta, state.theta_e);

    [omega_ref, omega_ref_rpm, load_torque] = reference_at_time(case_cfg, t);
    [iq_ref, pi_state] = speed_pi_step(omega_ref, state.omega_m, pi_state, control, Ts);
    refs.id = case_cfg.id_ref;
    refs.iq = iq_ref;

    meas.id = state.id;
    meas.iq = state.iq;
    meas.omega_m = state.omega_m;
    meas.omega_e = motor.pole_pairs * state.omega_m;
    meas.theta_e = state.theta_e;
    meas.torque_e = state.torque_e;

    controller_timer = tic;
    if strcmp(controller_name, 'conventional')
        [command, diag] = conventional_controller(meas, refs, prev, motor, inverter, sim);
        elapsed = toc(controller_timer);
        [state, applied] = apply_single_vector(state, command, motor, inverter, sim, load_torque);
    elseif strcmp(controller_name, 'c_dvmpc')
        [command, diag] = c_dvmpc_controller(meas, refs, prev, motor, inverter, control, sim);
        elapsed = toc(controller_timer);
        [state, applied] = apply_dual_vector(state, command, motor, inverter, sim, load_torque);
    else
        [command, diag] = wu2025_controller(meas, refs, prev, motor, inverter, control, sim);
        elapsed = toc(controller_timer);
        [state, applied] = apply_dual_vector(state, command, motor, inverter, sim, load_torque);
    end

    logs = store_log_sample(logs, k, t, meas, refs, omega_ref_rpm, load_torque, ...
        command, diag, elapsed);

    prev.second_switching_state = command.switching_state;
    prev.applied_voltage_alpha_beta = previous_voltage_for_delay(command, applied, sim);
    prev.vector_index = applied.last_vector_index;
end

result.controller = controller_name;
result.case = case_cfg;
result.motor = motor;
result.inverter = inverter;
result.control = control;
result.sim = sim;
result.logs = trim_logs(logs, n_steps);
end

function voltage_alpha_beta = previous_voltage_for_delay(command, applied, sim)
if isfield(sim, 'previous_dual_voltage_mode')
    mode = sim.previous_dual_voltage_mode;
else
    mode = 'equivalent';
end

switch lower(mode)
    case 'equivalent'
        voltage_alpha_beta = command.voltage_alpha_beta;
    case 'last_vector'
        voltage_alpha_beta = applied.last_voltage_alpha_beta;
    otherwise
        error('simulate_case:UnknownPreviousDualVoltageMode', ...
            'Unknown previous dual voltage mode %s.', mode);
end
end

function logs = preallocate_logs(n)
nan3 = NaN(n, 3);
logs.t = NaN(n, 1);
logs.id = NaN(n, 1);
logs.iq = NaN(n, 1);
logs.id_ref = NaN(n, 1);
logs.iq_ref = NaN(n, 1);
logs.ia = NaN(n, 1);
logs.ib = NaN(n, 1);
logs.ic = NaN(n, 1);
logs.omega_m = NaN(n, 1);
logs.omega_ref_rpm = NaN(n, 1);
logs.speed_rpm = NaN(n, 1);
logs.theta_e = NaN(n, 1);
logs.torque_e = NaN(n, 1);
logs.load_torque = NaN(n, 1);
logs.vector_index = NaN(n, 1);
logs.V1_index = NaN(n, 1);
logs.V2_index = NaN(n, 1);
logs.second_candidate_set = nan3;
logs.d1 = NaN(n, 1);
logs.d2 = NaN(n, 1);
logs.T1 = NaN(n, 1);
logs.T2 = NaN(n, 1);
logs.switch_transition = NaN(n, 1);
logs.adjacent_transition = NaN(n, 1);
logs.within_cycle_transition = NaN(n, 1);
logs.first_stage_eval_count = NaN(n, 1);
logs.second_stage_eval_count = NaN(n, 1);
logs.total_eval_count = NaN(n, 1);
logs.controller_time = NaN(n, 1);
logs.first_stage_costs = NaN(n, 8);
logs.second_stage_costs = NaN(n, 3);
logs.total_cost = NaN(n, 1);
end

function logs = store_log_sample(logs, k, t, meas, refs, omega_ref_rpm, load_torque, command, diag, elapsed)
logs.t(k) = t;
logs.id(k) = meas.id;
logs.iq(k) = meas.iq;
logs.id_ref(k) = refs.id;
logs.iq_ref(k) = refs.iq;
logs.omega_m(k) = meas.omega_m;
logs.speed_rpm(k) = meas.omega_m * 60 / (2*pi);
logs.omega_ref_rpm(k) = omega_ref_rpm;
logs.theta_e(k) = meas.theta_e;
logs.torque_e(k) = meas.torque_e;
logs.load_torque(k) = load_torque;

abc = inverse_clarke_transform(inverse_park_transform([meas.id; meas.iq], meas.theta_e));
logs.ia(k) = abc(1);
logs.ib(k) = abc(2);
logs.ic(k) = abc(3);

logs.vector_index(k) = command.vector_index;
logs.V1_index(k) = command.V1_index;
logs.V2_index(k) = command.V2_index;
logs.d1(k) = command.d1;
logs.d2(k) = command.d2;
logs.T1(k) = command.T1;
logs.T2(k) = command.T2;
logs.switch_transition(k) = diag.switch_transition;
logs.first_stage_eval_count(k) = diag.first_stage_eval_count;
logs.second_stage_eval_count(k) = diag.second_stage_eval_count;
logs.total_eval_count(k) = diag.total_eval_count;
logs.controller_time(k) = elapsed;
logs.first_stage_costs(k, :) = diag.first_stage_costs;
logs.total_cost(k) = diag.total_cost;

if isfield(diag, 'second_candidate_set')
    logs.second_candidate_set(k, :) = diag.second_candidate_set;
    logs.second_stage_costs(k, :) = diag.second_stage_costs;
    logs.adjacent_transition(k) = diag.adjacent_transition;
    logs.within_cycle_transition(k) = diag.within_cycle_transition;
else
    logs.second_stage_costs(k, :) = diag.second_stage_costs;
    logs.adjacent_transition(k) = diag.switch_transition;
    logs.within_cycle_transition(k) = 0;
end
end

function logs = trim_logs(logs, n)
names = fieldnames(logs);
for k = 1:numel(names)
    value = logs.(names{k});
    if size(value, 1) >= n
        logs.(names{k}) = value(1:n, :);
    end
end
end
