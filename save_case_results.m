function out_dir = save_case_results(result, metrics)
%SAVE_CASE_RESULTS Save config, time series, metrics, and execution log.
if nargin < 2
    metrics = struct();
end

controller_dir = result.controller;
out_dir = fullfile(result.sim.results_root, controller_dir, result.case.name);
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

case_cfg = result.case; %#ok<NASGU>
motor = result.motor; %#ok<NASGU>
inverter = result.inverter; %#ok<NASGU>
control = result.control; %#ok<NASGU>
sim = result.sim; %#ok<NASGU>
save(fullfile(out_dir, 'config.mat'), 'case_cfg', 'motor', 'inverter', 'control', 'sim');

logs = result.logs; %#ok<NASGU>
save(fullfile(out_dir, 'timeseries.mat'), 'logs');

write_metrics_csv(fullfile(out_dir, 'metrics.csv'), metrics);
write_execution_log(fullfile(out_dir, 'execution_log.txt'), result, metrics);
end

function write_metrics_csv(filename, metrics)
fid = fopen(filename, 'w');
if fid < 0
    error('save_case_results:FileOpenFailed', 'Could not write metrics.csv.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'metric,value\n');
names = fieldnames(metrics);
for k = 1:numel(names)
    value = metrics.(names{k});
    if isnumeric(value) && isscalar(value)
        fprintf(fid, '%s,%.12g\n', names{k}, value);
    elseif ischar(value) || isstring(value)
        fprintf(fid, '%s,%s\n', names{k}, char(value));
    end
end
end

function write_execution_log(filename, result, metrics)
fid = fopen(filename, 'w');
if fid < 0
    error('save_case_results:FileOpenFailed', 'Could not write execution_log.txt.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'controller=%s\n', result.controller);
fprintf(fid, 'case=%s\n', result.case.name);
fprintf(fid, 'samples=%d\n', numel(result.logs.t));
fprintf(fid, 'Ts_control=%.12g\n', result.sim.Ts_control);
fprintf(fid, 'Ts_simulation=%.12g\n', result.sim.Ts_simulation);
names = fieldnames(metrics);
for k = 1:numel(names)
    value = metrics.(names{k});
    if isnumeric(value) && isscalar(value)
        fprintf(fid, '%s=%.12g\n', names{k}, value);
    end
end
end
