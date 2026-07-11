function validate_cost_evaluation_count(result)
%VALIDATE_COST_EVALUATION_COUNT Verify expected cost-evaluation counts.
if nargin < 1 || isempty(result)
    return;
end

logs = result.logs;
if strcmpi(result.controller, 'wu2025')
    expected = [8, 3, 11];
elseif strcmpi(result.controller, 'c_dvmpc')
    expected = [27, 27, 54];
else
    expected = [8, 0, 8];
end

for k = 1:numel(logs.t)
    observed = [logs.first_stage_eval_count(k), logs.second_stage_eval_count(k), logs.total_eval_count(k)];
    if any(observed ~= expected)
        error('validate_cost_evaluation_count:Failed', ...
            'Cost-evaluation count mismatch at t=%.9g s, k=%d. Expected [%d %d %d], observed [%g %g %g].', ...
            logs.t(k), k, expected(1), expected(2), expected(3), observed(1), observed(2), observed(3));
    end
end
end
