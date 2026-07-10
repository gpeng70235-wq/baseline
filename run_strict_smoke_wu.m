function strict = run_strict_smoke_wu()
%RUN_STRICT_SMOKE_WU Run Wu/P-DVMPC smoke case and judge absolute fidelity.
initialize_paths();
cases = test_cases();
case_cfg = cases(strcmp({cases.name}, 'smoke'));
if isempty(case_cfg)
    error('run_strict_smoke_wu:MissingSmokeCase', 'Smoke case not found.');
end

motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();
fprintf('Running strict smoke / wu2025...\n');
result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
validate_full_simulation(result);
metrics = calculate_metrics(result);
save_case_results(result, metrics);
logs = result.logs;
steady = steady_window(logs.t);

strict.case_name = case_cfg.name;
strict.controller = 'wu2025';
strict.metrics = metrics;
strict.absolute = absolute_smoke_metrics(logs, steady);
strict.criteria = smoke_criteria();
strict.pass = judge_smoke(strict.absolute, strict.criteria);

out_dir = fullfile(result.sim.results_root, 'strict_smoke');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
write_strict_table(strict, fullfile(out_dir, 'wu2025_strict_smoke_metrics.csv'));
save(fullfile(out_dir, 'wu2025_strict_smoke.mat'), 'strict', 'result');
display_strict(strict);
end

function steady = steady_window(t)
steady = t >= 0.5 * max(t);
end

function absolute = absolute_smoke_metrics(logs, steady)
absolute.speed_pp_rpm = peak_to_peak(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak(logs.id(steady));
absolute.iq_pp_A = peak_to_peak(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.id_mean_abs_A = mean(abs(logs.id(steady)), 'omitnan');
absolute.iq_ref_mean_A = mean(logs.iq_ref(steady), 'omitnan');
absolute.iq_mean_error_A = mean(abs(logs.iq(steady) - logs.iq_ref(steady)), 'omitnan');
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
absolute.mean_d1 = mean(logs.d1(steady), 'omitnan');
absolute.mean_d2 = mean(logs.d2(steady), 'omitnan');
absolute.min_d1 = min(logs.d1(steady));
absolute.max_d1 = max(logs.d1(steady));
end

function criteria = smoke_criteria()
criteria.eval_count_exact = 11;
criteria.switching_frequency_target_Hz = 10000;
criteria.switching_frequency_tolerance_Hz = 2000;
criteria.speed_pp_max_rpm = 5;
criteria.id_pp_max_A = 3;
criteria.iq_pp_max_A = 3;
criteria.torque_pp_max_Nm = 1.5;
criteria.speed_mean_error_max_rpm = 3;
criteria.iq_mean_error_max_A = 2;
end

function pass = judge_smoke(absolute, criteria)
pass.eval_count = abs(absolute.mean_total_eval_count - criteria.eval_count_exact) < 1e-9;
pass.switching_frequency = abs(absolute.switching_frequency_Hz - criteria.switching_frequency_target_Hz) <= ...
    criteria.switching_frequency_tolerance_Hz;
pass.speed_pp = absolute.speed_pp_rpm <= criteria.speed_pp_max_rpm;
pass.id_pp = absolute.id_pp_A <= criteria.id_pp_max_A;
pass.iq_pp = absolute.iq_pp_A <= criteria.iq_pp_max_A;
pass.torque_pp = absolute.torque_pp_Nm <= criteria.torque_pp_max_Nm;
pass.speed_mean_error = absolute.speed_mean_error_rpm <= criteria.speed_mean_error_max_rpm;
pass.iq_mean_error = absolute.iq_mean_error_A <= criteria.iq_mean_error_max_A;
pass.overall = all(struct2array(pass));
end

function value = peak_to_peak(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end

function write_strict_table(strict, path)
fid = fopen(path, 'w');
if fid < 0
    error('run_strict_smoke_wu:FileOpenFailed', 'Could not write %s.', path);
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'metric,value,pass\n');
names = fieldnames(strict.absolute);
for k = 1:numel(names)
    name = names{k};
    pass_value = '';
    if isfield(strict.pass, name)
        pass_value = string(strict.pass.(name));
    end
    fprintf(fid, '%s,%.12g,%s\n', name, strict.absolute.(name), pass_value);
end
fprintf(fid, 'overall,%.12g,%s\n', double(strict.pass.overall), string(strict.pass.overall));
end

function display_strict(strict)
fprintf('Strict Wu smoke result: overall=%d\n', strict.pass.overall);
disp(strict.absolute);
disp(strict.pass);
end
