function report = run_strict_full_wu()
%RUN_STRICT_FULL_WU Run Wu/P-DVMPC across base and paper-like cases.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();

torque_constant = motor_torque_constant(motor);
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
control.current_limit = max(control.current_limit, limit_for_14Nm);
control.speed_integrator_limit = control.current_limit;

cases = strict_full_cases();
rows = {};
case_reports = struct();
for k = 1:numel(cases)
    case_cfg = cases(k);
    fprintf('Running strict full %s / wu2025...\n', case_cfg.name);
    try
        result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        metrics = calculate_metrics(result);
        save_case_results(result, metrics);
        absolute = absolute_case_metrics(result.logs);
        pass = judge_case(absolute, case_cfg.name);
        failed = '';
    catch err
        result = [];
        metrics = empty_metrics();
        absolute = empty_absolute();
        pass = empty_pass();
        failed = err.identifier;
    end
    rows(end + 1, :) = make_row(case_cfg.name, metrics, absolute, pass, failed); %#ok<AGROW>
    case_reports.(matlab.lang.makeValidName(case_cfg.name)).result = result;
    case_reports.(matlab.lang.makeValidName(case_cfg.name)).metrics = metrics;
    case_reports.(matlab.lang.makeValidName(case_cfg.name)).absolute = absolute;
    case_reports.(matlab.lang.makeValidName(case_cfg.name)).pass = pass;
end

report.table = cell2table(rows, 'VariableNames', {'case_name', ...
    'current_rmse_A', 'phase_current_thd_percent', 'torque_ripple_peak_to_peak_Nm', ...
    'average_leg_switching_frequency_Hz', 'mean_total_eval_count', ...
    'speed_pp_rpm', 'id_pp_A', 'iq_pp_A', 'torque_pp_Nm', ...
    'speed_mean_error_rpm', 'iq_mean_error_A', 'eval_pass', 'switch_pass', ...
    'stability_pass', 'overall_pass', 'failed'});
report.cases = case_reports;

out_dir = fullfile(sim.results_root, 'strict_full');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(report.table, fullfile(out_dir, 'wu2025_strict_full_metrics.csv'));
save(fullfile(out_dir, 'wu2025_strict_full_report.mat'), 'report');
disp(report.table);
end

function cases = strict_full_cases()
base = test_cases();
paper(1) = make_case('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
paper(2) = make_case('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
paper(3) = make_case('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
cases = [base, paper];
end

function c = make_case(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
motor = motor_params();
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_initial_rpm;
c.initial_id = 0;
c.initial_iq = torque_to_iq(load_initial, motor);
c.speed_profile.initial_rpm = speed_initial_rpm;
c.speed_profile.final_rpm = speed_final_rpm;
c.speed_profile.step_time = speed_step_time;
c.load_profile.initial_torque = load_initial;
c.load_profile.final_torque = load_final;
c.load_profile.step_time = load_step_time;
end

function absolute = absolute_case_metrics(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.speed_pp_rpm = peak_to_peak(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak(logs.id(steady));
absolute.iq_pp_A = peak_to_peak(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.iq_mean_error_A = mean(abs(logs.iq(steady) - logs.iq_ref(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function pass = judge_case(absolute, case_name)
pass.eval = abs(absolute.mean_total_eval_count - 11) < 1e-9;
pass.switch = absolute.switching_frequency_Hz >= 8000 && absolute.switching_frequency_Hz <= 12000;
if contains(case_name, 'paper')
    speed_limit = 60;
    torque_limit = 4.0;
    current_limit = 12.0;
    speed_error_limit = 60;
else
    speed_limit = 12;
    torque_limit = 2.0;
    current_limit = 5.0;
    speed_error_limit = 8;
end
pass.stability = absolute.speed_pp_rpm <= speed_limit && ...
    absolute.torque_pp_Nm <= torque_limit && ...
    absolute.id_pp_A <= current_limit && ...
    absolute.iq_pp_A <= current_limit && ...
    absolute.speed_mean_error_rpm <= speed_error_limit;
pass.overall = pass.eval && pass.switch && pass.stability;
end

function row = make_row(case_name, metrics, absolute, pass, failed)
row = {case_name, metrics.current_rmse_A, metrics.phase_current_thd_percent, ...
    metrics.torque_ripple_peak_to_peak_Nm, metrics.average_leg_switching_frequency_Hz, ...
    metrics.mean_total_eval_count, absolute.speed_pp_rpm, absolute.id_pp_A, ...
    absolute.iq_pp_A, absolute.torque_pp_Nm, absolute.speed_mean_error_rpm, ...
    absolute.iq_mean_error_A, pass.eval, pass.switch, pass.stability, ...
    pass.overall, failed};
end

function metrics = empty_metrics()
metrics.current_rmse_A = NaN;
metrics.phase_current_thd_percent = NaN;
metrics.torque_ripple_peak_to_peak_Nm = NaN;
metrics.average_leg_switching_frequency_Hz = NaN;
metrics.mean_total_eval_count = NaN;
end

function absolute = empty_absolute()
absolute.speed_pp_rpm = NaN;
absolute.id_pp_A = NaN;
absolute.iq_pp_A = NaN;
absolute.torque_pp_Nm = NaN;
absolute.speed_mean_error_rpm = NaN;
absolute.iq_mean_error_A = NaN;
absolute.switching_frequency_Hz = NaN;
absolute.mean_total_eval_count = NaN;
end

function pass = empty_pass()
pass.eval = false;
pass.switch = false;
pass.stability = false;
pass.overall = false;
end

function value = peak_to_peak(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
