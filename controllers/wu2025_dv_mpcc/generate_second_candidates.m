function candidates = generate_second_candidates(V1_index, prediction_error)
%GENERATE_SECOND_CANDIDATES Three candidates with one switching-leg change.
states = switching_state_table();
idx = V1_index + 1;
if idx < 1 || idx > 8 || idx ~= round(idx)
    error('generate_second_candidates:IndexOutOfRange', 'V1_index must be 0..7.');
end

base_state = states(idx, :);
hamming = sum(abs(states - base_state), 2);
candidate_indices = find(hamming == 1).' - 1;

assert(numel(candidate_indices) == 3, 'generate_second_candidates:CandidateCount', ...
    'Second-vector candidate count must be exactly three.');

prediction_error = prediction_error(:);
if prediction_error(1) >= 0 && prediction_error(2) >= 0
    region_or_sector = 'Delta_id>=0_Delta_iq>=0';
elseif prediction_error(1) < 0 && prediction_error(2) < 0
    region_or_sector = 'Delta_id<0_Delta_iq<0';
elseif prediction_error(1) >= 0 && prediction_error(2) < 0
    region_or_sector = 'Delta_id>=0_Delta_iq<0';
else
    region_or_sector = 'Delta_id<0_Delta_iq>=0';
end

candidates.candidate_indices = candidate_indices;
candidates.region_or_sector = region_or_sector;
candidates.prediction_error_d = prediction_error(1);
candidates.prediction_error_q = prediction_error(2);
candidates.base_switching_state = base_state;
candidates.candidate_switching_states = states(candidate_indices + 1, :);
end
