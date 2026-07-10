function report = run_highres_torque_diagnostics()
%RUN_HIGHRES_TORQUE_DIAGNOSTICS Log torque at Ts_simulation resolution.
initialize_paths();

motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();
sim.results_root = fullfile(sim.results_root, 'highres_torque_diagnostics');

torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
control.current_limit = max(control.current_limit, limit_for_14Nm);
control.speed_integrator_limit = control.current_limit;

cases = make_paper_cases();
controllers = {'c_dvmpc', 'wu2025'};
rows = {};
for c = 1:numel(cases)
    for k = 1:numel(controllers)
        fprintf('Running high-res torque diagnostic %s / %s...\n', ...
            controllers{k}, cases(c).name);
        trace = simulate_case_highres(cases(c), controllers{k}, motor, inverter, control, sim);
        rows(end + 1, :) = make_metric_row(cases(c).name, controllers{k}, trace, sim); %#ok<AGROW>
        save_highres_trace(trace, cases(c).name, controllers{k}, sim);
    end
end

report.metrics = cell2table(rows, 'VariableNames', {'case_name','controller', ...
    'control_sample_torque_pp_Nm','highres_torque_pp_Nm', ...
    'highres_last_50ms_torque_pp_Nm','highres_fast_pp_20ms_Nm', ...
    'highres_iq_pp_A','highres_iq_fast_pp_20ms_A', ...
    'highres_speed_pp_rpm'});

out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'highres_torque_diagnostics.csv'));
end

function trace = simulate_case_highres(case_cfg, controller_name, motor, inverter, control, sim)
Ts = sim.Ts_control;
n_steps = floor(case_cfg.t_end / Ts) + 1;
max_substeps = ceil(case_cfg.t_end / sim.Ts_simulation) + n_steps + 10;

state.id = case_cfg.initial_id;
state.iq = case_cfg.initial_iq;
state.omega_m = case_cfg.initial_speed_rpm * 2*pi / 60;
state.theta_m = 0;
state.theta_e = 0;
state.torque_e = 1.5 * motor.pole_pairs * ...
    (motor.psi_f * state.iq + (motor.Ld - motor.Lq) * state.id * state.iq);

torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
pi_state.integrator = case_cfg.load_profile.initial_torque / torque_constant;
pi_state.integrator = min(max(pi_state.integrator, -control.current_limit), control.current_limit);

prev.second_switching_state = control.initial_previous_switching_state;
prev.applied_voltage_alpha_beta = [0; 0];
prev.applied_voltage_dq = control.initial_previous_voltage_dq;
prev.vector_index = control.initial_previous_vector_index;

trace.t = NaN(max_substeps, 1);
trace.torque = NaN(max_substeps, 1);
trace.iq = NaN(max_substeps, 1);
trace.speed_rpm = NaN(max_substeps, 1);
trace.control_t = NaN(n_steps, 1);
trace.control_torque = NaN(n_steps, 1);
trace.controller = controller_name;
trace.case_name = case_cfg.name;
row = 0;

for step = 1:n_steps
    t0 = (step - 1) * Ts;
    prev.applied_voltage_dq = park_transform(prev.applied_voltage_alpha_beta, state.theta_e);

    [omega_ref, ~, load_torque] = reference_at_time(case_cfg, t0);
    [iq_ref, pi_state] = speed_pi_step(omega_ref, state.omega_m, pi_state, control, Ts);
    refs.id = case_cfg.id_ref;
    refs.iq = iq_ref;

    meas.id = state.id;
    meas.iq = state.iq;
    meas.omega_m = state.omega_m;
    meas.omega_e = motor.pole_pairs * state.omega_m;
    meas.theta_e = state.theta_e;
    meas.torque_e = state.torque_e;

    if strcmpi(controller_name, 'c_dvmpc')
        [command, ~] = c_dvmpc_controller(meas, refs, prev, motor, inverter, control, sim);
    elseif strcmpi(controller_name, 'wu2025')
        [command, ~] = wu2025_controller(meas, refs, prev, motor, inverter, control, sim);
    else
        error('run_highres_torque_diagnostics:UnknownController', ...
            'Only c_dvmpc and wu2025 are supported.');
    end

    trace.control_t(step) = t0;
    trace.control_torque(step) = state.torque_e;

    [state, applied, subtrace] = apply_command_highres(state, command, motor, inverter, sim, load_torque, t0);
    n = numel(subtrace.t);
    trace.t(row + (1:n)) = subtrace.t;
    trace.torque(row + (1:n)) = subtrace.torque;
    trace.iq(row + (1:n)) = subtrace.iq;
    trace.speed_rpm(row + (1:n)) = subtrace.speed_rpm;
    row = row + n;

    prev.second_switching_state = command.switching_state;
    prev.applied_voltage_alpha_beta = applied.last_voltage_alpha_beta;
    prev.vector_index = applied.last_vector_index;
end

fields = {'t','torque','iq','speed_rpm'};
for k = 1:numel(fields)
    trace.(fields{k}) = trace.(fields{k})(1:row);
end
end

function [state, applied, subtrace] = apply_command_highres(state, command, motor, inverter, sim, load_torque, t0)
table = voltage_vector_table(inverter);
if strcmpi(sim.dual_application_mode, 'average')
    sequence = {-1, sim.Ts_control, command.voltage_alpha_beta};
else
    sequence = dual_sequence(command, sim);
end

subtrace.t = [];
subtrace.torque = [];
subtrace.iq = [];
subtrace.speed_rpm = [];
elapsed = 0;
last_vector_index = command.V2_index;
last_voltage_alpha_beta = command.V2_voltage_alpha_beta;

for k = 1:size(sequence, 1)
    vector_index = sequence{k, 1};
    duration = sequence{k, 2};
    voltage_alpha_beta = sequence{k, 3};
    remaining = duration;
    if vector_index >= 0
        last_vector_index = vector_index;
        last_voltage_alpha_beta = table.alpha_beta(:, vector_index + 1);
    else
        last_voltage_alpha_beta = voltage_alpha_beta;
    end

    while remaining > 0
        dt = min(sim.Ts_simulation, remaining);
        voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
        state = ipmsm_model(state, voltage_dq, load_torque, motor, dt);
        elapsed = elapsed + dt;
        remaining = remaining - dt;

        subtrace.t(end + 1, 1) = t0 + elapsed; %#ok<AGROW>
        subtrace.torque(end + 1, 1) = state.torque_e; %#ok<AGROW>
        subtrace.iq(end + 1, 1) = state.iq; %#ok<AGROW>
        subtrace.speed_rpm(end + 1, 1) = state.omega_m * 60 / (2*pi); %#ok<AGROW>
    end
end

applied.last_vector_index = last_vector_index;
applied.last_voltage_alpha_beta = last_voltage_alpha_beta;
end

function sequence = dual_sequence(command, sim)
if isfield(sim, 'dual_sequence_mode')
    mode = sim.dual_sequence_mode;
else
    mode = 'v1_then_v2';
end

switch lower(mode)
    case 'v1_then_v2'
        sequence = {command.V1_index, command.T1, command.V1_voltage_alpha_beta; ...
            command.V2_index, command.T2, command.V2_voltage_alpha_beta};
    case 'v2_then_v1'
        sequence = {command.V2_index, command.T2, command.V2_voltage_alpha_beta; ...
            command.V1_index, command.T1, command.V1_voltage_alpha_beta};
    case 'v2_split'
        sequence = {command.V2_index, 0.5 * command.T2, command.V2_voltage_alpha_beta; ...
            command.V1_index, command.T1, command.V1_voltage_alpha_beta; ...
            command.V2_index, 0.5 * command.T2, command.V2_voltage_alpha_beta};
    case 'v1_split'
        sequence = {command.V1_index, 0.5 * command.T1, command.V1_voltage_alpha_beta; ...
            command.V2_index, command.T2, command.V2_voltage_alpha_beta; ...
            command.V1_index, 0.5 * command.T1, command.V1_voltage_alpha_beta};
    otherwise
        error('run_highres_torque_diagnostics:UnknownDualSequenceMode', ...
            'Unknown dual sequence mode %s.', mode);
end
durations = cell2mat(sequence(:, 2));
sequence = sequence(durations > 0, :);
end

function row = make_metric_row(case_name, controller, trace, sim)
mask = trace.t >= trace.t(end) * sim.steady_state_fraction;
last_50ms = trace.t >= trace.t(end) - 0.05;
control_mask = trace.control_t >= trace.control_t(end) * sim.steady_state_fraction;

row = {case_name, controller, pp(trace.control_torque(control_mask)), ...
    pp(trace.torque(mask)), pp(trace.torque(last_50ms)), ...
    detrended_pp(trace.torque, trace.t, mask, 0.020), ...
    pp(trace.iq(mask)), detrended_pp(trace.iq, trace.t, mask, 0.020), ...
    pp(trace.speed_rpm(mask))};
end

function save_highres_trace(trace, case_name, controller, sim)
out_dir = fullfile(sim.results_root, controller, case_name);
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
save(fullfile(out_dir, 'highres_trace.mat'), 'trace');
end

function value = pp(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end

function value = detrended_pp(x, t, mask, window_s)
x = x(:);
t = t(:);
mask = mask(:) & isfinite(x) & isfinite(t);
if ~any(mask)
    value = NaN;
    return;
end
Ts = median(diff(t(isfinite(t))));
window_n = max(3, round(window_s / Ts));
trend = movmean(x, window_n, 'omitnan');
value = pp(x(mask) - trend(mask));
end

function cases = make_paper_cases()
cases(1) = make_case('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
cases(2) = make_case('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
cases(3) = make_case('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
end

function c = make_case(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_initial_rpm;
c.initial_id = 0;
c.initial_iq = load_initial / 0.36;
c.speed_profile.initial_rpm = speed_initial_rpm;
c.speed_profile.final_rpm = speed_final_rpm;
c.speed_profile.step_time = speed_step_time;
c.load_profile.initial_torque = load_initial;
c.load_profile.final_torque = load_final;
c.load_profile.step_time = load_step_time;
end
