function validate_vector_logic(result)
%VALIDATE_VECTOR_LOGIC Check V1/V2/candidate mapping.
states = switching_state_table();
if size(states, 1) ~= 8 || size(states, 2) ~= 3
    error('validate_vector_logic:StateTableSize', 'Switching state table must be 8x3.');
end

for v = 0:7
    c = generate_second_candidates(v, [0; 0]);
    if numel(c.candidate_indices) ~= 3
        error('validate_vector_logic:CandidateCount', 'u%d has %d candidates.', v, numel(c.candidate_indices));
    end
    for k = 1:numel(c.candidate_indices)
        h = sum(abs(states(v + 1, :) - states(c.candidate_indices(k) + 1, :)));
        if h ~= 1
            error('validate_vector_logic:HammingMismatch', 'u%d candidate u%d has Hamming distance %d.', v, c.candidate_indices(k), h);
        end
    end
end

if nargin < 1 || isempty(result)
    return;
end

logs = result.logs;
if ~strcmpi(result.controller, 'wu2025') && ~strcmpi(result.controller, 'c_dvmpc')
    return;
end

for k = 1:numel(logs.t)
    v1 = logs.V1_index(k);
    v2 = logs.V2_index(k);
    cand = logs.second_candidate_set(k, :);
    if ~isfinite(v1) || v1 < 0 || v1 > 7 || v1 ~= round(v1)
        fail('V1 index out of range', logs, k);
    end
    if ~isfinite(v2) || v2 < 0 || v2 > 7 || v2 ~= round(v2)
        fail('V2 index out of range', logs, k);
    end
    if strcmpi(result.controller, 'wu2025')
        if any(~isfinite(cand)) || numel(unique(cand)) ~= 3 || ~ismember(v2, cand)
            fail('V2 is not inside the recorded three-candidate set', logs, k);
        end
    end
end
end

function fail(message, logs, k)
error('validate_vector_logic:Failed', '%s at t=%.9g s, k=%d, V1=%g, V2=%g.', ...
    message, logs.t(k), k, logs.V1_index(k), logs.V2_index(k));
end
