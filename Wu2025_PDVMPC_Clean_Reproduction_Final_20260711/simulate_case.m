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
if strcmp(controller_name, 'wu2025') && isfield(control, 'wu_enforce_paper_core') && control.wu_enforce_paper_core
    validate_wu2025_core_config(control, sim);
end

Ts = sim.Ts_control;
n_steps = floor(case_cfg.t_end / Ts) + 1;
plant_motor = scaled_plant_motor(motor, sim);

state.id = case_cfg.initial_id;
state.iq = case_cfg.initial_iq;
state.omega_m = case_cfg.initial_speed_rpm * 2*pi / 60;
state.theta_m = 0;
state.theta_e = 0;
state.torque_e = motor_torque(state.id, state.iq, plant_motor);
scope_meas.id = state.id;
scope_meas.iq = state.iq;

torque_constant = motor_torque_constant(motor);
pi_state.integrator = case_cfg.load_profile.initial_torque / torque_constant;
pi_state.integrator = min(max(pi_state.integrator, -control.current_limit), control.current_limit);

prev.second_switching_state = control.initial_previous_switching_state;
prev.applied_voltage_alpha_beta = [0; 0];
prev.applied_voltage_dq = control.initial_previous_voltage_dq;
prev.vector_index = control.initial_previous_vector_index;
prev.predicted_current = [state.id; state.iq];
prev.predicted_current_first_vector = [state.id; state.iq];
prev.predicted_current_two_step = [state.id; state.iq];
prev.predicted_current_one_step = [state.id; state.iq];
prev.dual_command = initial_dual_command(control.initial_previous_vector_index, Ts);

logs = preallocate_logs(n_steps);

for k = 1:n_steps
    t = (k - 1) * Ts;
    controller_motor = scheduled_controller_motor(motor, case_cfg, t);
    prev.applied_voltage_dq = park_transform(prev.applied_voltage_alpha_beta, state.theta_e);

    [omega_ref, omega_ref_rpm, load_torque] = reference_at_time(case_cfg, t);
    [iq_ref, pi_state] = speed_pi_step(omega_ref, state.omega_m, pi_state, control, Ts);
    refs.id = case_cfg.id_ref;
    refs.iq = iq_ref;

    meas.id = state.id;
    meas.iq = state.iq;
    meas.omega_m = state.omega_m;
    meas.omega_e = controller_motor.pole_pairs * state.omega_m;
    meas.theta_e = state.theta_e;
    meas.torque_e = state.torque_e;
    scope_meas = update_scope_current_measurement(scope_meas, state, sim, Ts);
    meas.id_scope = scope_meas.id;
    meas.iq_scope = scope_meas.iq;

    controller_timer = tic;
    if strcmp(controller_name, 'conventional')
        [command, diag] = conventional_controller(meas, refs, prev, controller_motor, inverter, sim);
        elapsed = toc(controller_timer);
        [state, applied] = apply_single_vector(state, command, plant_motor, inverter, sim, load_torque);
    elseif strcmp(controller_name, 'c_dvmpc')
        [command, diag] = c_dvmpc_controller(meas, refs, prev, controller_motor, inverter, control, sim);
        elapsed = toc(controller_timer);
        plant_command = dual_command_for_plant(command, prev.dual_command, sim);
        [state, applied] = apply_dual_vector(state, plant_command, plant_motor, inverter, sim, load_torque, prev.dual_command);
    else
        [command, diag] = wu2025_controller(meas, refs, prev, controller_motor, inverter, control, sim);
        elapsed = toc(controller_timer);
        plant_command = dual_command_for_plant(command, prev.dual_command, sim);
        [state, applied] = apply_dual_vector(state, plant_command, plant_motor, inverter, sim, load_torque, prev.dual_command);
    end

    logs = store_log_sample(logs, k, t, meas, refs, omega_ref_rpm, load_torque, ...
        command, diag, elapsed);

    prev.second_switching_state = command.switching_state;
    if uses_one_sample_command_delay(sim)
        % The command selected now is the voltage acting during the next
        % interval and therefore the input to the next Eq. (4) prediction.
        prev.applied_voltage_alpha_beta = command.voltage_alpha_beta;
    else
        prev.applied_voltage_alpha_beta = previous_voltage_for_delay(command, applied, sim);
    end
    prev.vector_index = applied.last_vector_index;
    if isfield(command, 'type') && strcmpi(command.type, 'dual_vector')
        prev.dual_command = command;
    end
    if isfield(diag, 'first') && isfield(diag.first, 'predicted_current_V1')
        prev.predicted_current = diag.first.predicted_current_V1;
        prev.predicted_current_two_step = prev.predicted_current_first_vector;
        prev.predicted_current_first_vector = diag.first.predicted_current_V1;
        prev.predicted_current_one_step = diag.first.delay_compensated_current;
    end
end

result.controller = controller_name;
result.case = case_cfg;
result.motor = motor;
result.plant_motor = plant_motor;
result.inverter = inverter;
result.control = control;
result.sim = sim;
result.logs = trim_logs(logs, n_steps);
end

function active_motor = scheduled_controller_motor(base_motor, case_cfg, t)
active_motor = base_motor;
if ~isfield(case_cfg, 'controller_parameter_schedule') || ...
        isempty(case_cfg.controller_parameter_schedule)
    return;
end
schedule = case_cfg.controller_parameter_schedule;
index = find(t >= schedule.times, 1, 'last');
if isempty(index), index = 1; end
scale = schedule.scales(index);
switch schedule.parameter
    case 'Rs'
        active_motor.Rs = base_motor.Rs * scale;
    case 'Ls'
        active_motor.Ld = base_motor.Ld * scale;
        active_motor.Lq = base_motor.Lq * scale;
    case 'psi_f'
        active_motor.psi_f = base_motor.psi_f * scale;
    otherwise
        error('simulate_case:UnknownControllerParameterSchedule', ...
            'Unknown scheduled controller parameter %s.', schedule.parameter);
end
end

function plant_motor = scaled_plant_motor(motor, sim)
if isfield(sim, 'plant_motor_override') && ~isempty(sim.plant_motor_override)
    plant_motor = sim.plant_motor_override;
    return;
end
plant_motor = motor;
plant_motor.Rs = motor.Rs * get_scale(sim, 'plant_Rs_scale');
L_scale = get_scale(sim, 'plant_L_scale');
plant_motor.Ld = motor.Ld * L_scale;
plant_motor.Lq = motor.Lq * L_scale;
psi_scale = get_scale(sim, 'plant_psi_f_scale');
plant_motor.psi_f = motor.psi_f * psi_scale;
if isfield(plant_motor, 'torque_constant_mode') && ...
        strcmpi(plant_motor.torque_constant_mode, 'rated_table')
    plant_motor.rated_table_torque_constant = ...
        motor.rated_table_torque_constant * psi_scale;
end
end

function value = get_scale(sim, field_name)
if isfield(sim, field_name)
    value = sim.(field_name);
else
    value = 1.0;
end
if ~isscalar(value) || ~isfinite(value) || value <= 0
    error('simulate_case:InvalidPlantParameterScale', ...
        '%s must be a positive finite scalar.', field_name);
end
end

function plant_command = dual_command_for_plant(command, previous_command, sim)
if uses_one_sample_command_delay(sim)
    if isfield(sim, 'dual_timing_mode') && strcmpi(sim.dual_timing_mode, 'midpoint_pwm')
        error('simulate_case:UnsupportedDelayedMidpointTiming', ...
            'one_sample command delay is not combined with midpoint_pwm timing.');
    end
    plant_command = previous_command;
else
    plant_command = command;
end
end

function tf = uses_one_sample_command_delay(sim)
if isfield(sim, 'dual_command_delay_mode')
    mode = sim.dual_command_delay_mode;
else
    mode = 'immediate';
end
switch lower(mode)
    case 'immediate'
        tf = false;
    case 'one_sample'
        tf = true;
    otherwise
        error('simulate_case:UnknownDualCommandDelayMode', ...
            'Unknown dual command delay mode %s.', mode);
end
end

function command = initial_dual_command(vector_index, Ts)
command.type = 'dual_vector';
command.V1_index = vector_index;
command.V2_index = vector_index;
command.T1 = Ts;
command.T2 = 0;
command.d1 = 1;
command.d2 = 0;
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
    case 'midpoint_vector'
        half_period = 0.5 * sim.Ts_control;
        if command.T1 >= half_period
            voltage_alpha_beta = command.V1_voltage_alpha_beta;
        else
            voltage_alpha_beta = command.V2_voltage_alpha_beta;
        end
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
logs.id_scope = NaN(n, 1);
logs.iq_scope = NaN(n, 1);
logs.id_ref = NaN(n, 1);
logs.iq_ref = NaN(n, 1);
logs.ia = NaN(n, 1);
logs.ib = NaN(n, 1);
logs.ic = NaN(n, 1);
logs.ia_scope = NaN(n, 1);
logs.ib_scope = NaN(n, 1);
logs.ic_scope = NaN(n, 1);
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
logs.prediction_error_d = NaN(n, 1);
logs.prediction_error_q = NaN(n, 1);
logs.second_predicted_error_d = NaN(n, 1);
logs.second_predicted_error_q = NaN(n, 1);
logs.first_predicted_current_d = NaN(n, 1);
logs.first_predicted_current_q = NaN(n, 1);
end

function logs = store_log_sample(logs, k, t, meas, refs, omega_ref_rpm, load_torque, command, diag, elapsed)
logs.t(k) = t;
logs.id(k) = meas.id;
logs.iq(k) = meas.iq;
logs.id_scope(k) = meas.id_scope;
logs.iq_scope(k) = meas.iq_scope;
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

abc_scope = inverse_clarke_transform(inverse_park_transform([meas.id_scope; meas.iq_scope], meas.theta_e));
logs.ia_scope(k) = abc_scope(1);
logs.ib_scope(k) = abc_scope(2);
logs.ic_scope(k) = abc_scope(3);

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
    if isfield(diag, 'first') && isfield(diag.first, 'prediction_error')
        logs.prediction_error_d(k) = diag.first.prediction_error(1);
        logs.prediction_error_q(k) = diag.first.prediction_error(2);
    end
    if isfield(diag, 'first') && isfield(diag.first, 'predicted_current_V1')
        logs.first_predicted_current_d(k) = diag.first.predicted_current_V1(1);
        logs.first_predicted_current_q(k) = diag.first.predicted_current_V1(2);
    end
    if isfield(diag, 'second') && isfield(diag.second, 'selected_predicted_error')
        logs.second_predicted_error_d(k) = diag.second.selected_predicted_error(1);
        logs.second_predicted_error_q(k) = diag.second.selected_predicted_error(2);
    end
else
    logs.second_stage_costs(k, :) = diag.second_stage_costs;
    logs.adjacent_transition(k) = diag.switch_transition;
    logs.within_cycle_transition(k) = 0;
end
end

function scope_meas = update_scope_current_measurement(scope_meas, state, sim, Ts)
if isfield(sim, 'paper_plot_current_cutoff_Hz')
    cutoff_Hz = sim.paper_plot_current_cutoff_Hz;
else
    cutoff_Hz = inf;
end

if isinf(cutoff_Hz)
    scope_meas.id = state.id;
    scope_meas.iq = state.iq;
    return;
end

tau = 1 / (2 * pi * cutoff_Hz);
alpha = Ts / (tau + Ts);
scope_meas.id = scope_meas.id + alpha * (state.id - scope_meas.id);
scope_meas.iq = scope_meas.iq + alpha * (state.iq - scope_meas.iq);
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
