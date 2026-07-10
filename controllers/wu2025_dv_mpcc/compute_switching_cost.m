function out = compute_switching_cost(previous_switching_state, candidate_switching_state, lambda, current_tracking_cost)
%COMPUTE_SWITCHING_COST Paper Eq. (14)-(15).
if nargin < 4
    current_tracking_cost = 0;
end
previous_switching_state = previous_switching_state(:).';
candidate_switching_state = candidate_switching_state(:).';

if numel(previous_switching_state) ~= 3 || numel(candidate_switching_state) ~= 3
    error('compute_switching_cost:InvalidStateSize', 'Switching states must contain three elements.');
end

transition_number = sum(abs(previous_switching_state - candidate_switching_state));
switching_cost = lambda * transition_number;
total_cost = current_tracking_cost + switching_cost;

out.switch_transition_number = transition_number;
out.current_tracking_cost = current_tracking_cost;
out.switching_cost = switching_cost;
out.total_cost = total_cost;
end
