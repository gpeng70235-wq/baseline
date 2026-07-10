function validate_full_simulation(result)
%VALIDATE_FULL_SIMULATION Guard against nonfinite/divergent results.
logs = result.logs;
fields = {'id', 'iq', 'speed_rpm', 'torque_e', 'total_cost'};
for f = 1:numel(fields)
    values = logs.(fields{f});
    bad = find(~isfinite(values), 1);
    if ~isempty(bad)
        fail(['NaN/Inf in ' fields{f}], logs, bad);
    end
end

if max(abs(logs.id)) > result.sim.max_current_abs
    [~, k] = max(abs(logs.id));
    fail('d-axis current divergence', logs, k);
end
if max(abs(logs.iq)) > result.sim.max_current_abs
    [~, k] = max(abs(logs.iq));
    fail('q-axis current divergence', logs, k);
end
if max(abs(logs.speed_rpm)) > result.sim.max_speed_abs_rpm
    [~, k] = max(abs(logs.speed_rpm));
    fail('speed divergence', logs, k);
end
if max(abs(logs.torque_e)) > result.sim.max_torque_abs
    [~, k] = max(abs(logs.torque_e));
    fail('abnormal torque magnitude', logs, k);
end

bad_vector = find(logs.vector_index < 0 | logs.vector_index > 7 | logs.vector_index ~= round(logs.vector_index), 1);
if ~isempty(bad_vector)
    fail('vector index out of range', logs, bad_vector);
end

if strcmpi(result.controller, 'wu2025') || strcmpi(result.controller, 'c_dvmpc')
    validate_vector_logic(result);
    validate_duty_ratio(result);
    validate_cost_evaluation_count(result);
else
    validate_cost_evaluation_count(result);
end
end

function fail(message, logs, k)
error('validate_full_simulation:Failed', ...
    '%s at t=%.9g s, k=%d, id=%g, iq=%g, speed_rpm=%g, torque=%g, vector=%g.', ...
    message, logs.t(k), k, logs.id(k), logs.iq(k), logs.speed_rpm(k), logs.torque_e(k), logs.vector_index(k));
end
