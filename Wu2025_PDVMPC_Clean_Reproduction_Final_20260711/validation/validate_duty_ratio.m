function validate_duty_ratio(result)
%VALIDATE_DUTY_RATIO Check duty and duration legality.
if nargin < 1 || isempty(result)
    compute_vector_duration(1, 2, 1e-4, 1e-12);
    return;
end

logs = result.logs;
tol = result.sim.duration_tolerance;
if ~strcmpi(result.controller, 'wu2025') && ~strcmpi(result.controller, 'c_dvmpc')
    return;
end

for k = 1:numel(logs.t)
    values = [logs.d1(k), logs.d2(k), logs.T1(k), logs.T2(k)];
    if any(~isfinite(values))
        fail('NaN/Inf duty or duration', logs, k);
    end
    if logs.d1(k) < -tol || logs.d2(k) < -tol || logs.T1(k) < -tol || logs.T2(k) < -tol
        fail('Negative duty or duration', logs, k);
    end
    if abs(logs.d1(k) + logs.d2(k) - 1) > 1e-8
        fail('d1+d2 mismatch', logs, k);
    end
    if abs(logs.T1(k) + logs.T2(k) - result.sim.Ts_control) > 1e-10
        fail('T1+T2 mismatch', logs, k);
    end
end
end

function fail(message, logs, k)
error('validate_duty_ratio:Failed', '%s at t=%.9g s, k=%d, d1=%g, d2=%g, T1=%g, T2=%g.', ...
    message, logs.t(k), k, logs.d1(k), logs.d2(k), logs.T1(k), logs.T2(k));
end
