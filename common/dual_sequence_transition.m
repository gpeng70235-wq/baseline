function out = dual_sequence_transition(prev_state, V1_state, V2_state, sim)
%DUAL_SEQUENCE_TRANSITION Count switching transitions for the configured sequence.
if isfield(sim, 'dual_sequence_mode')
    mode = sim.dual_sequence_mode;
else
    mode = 'v1_then_v2';
end

prev_state = prev_state(:).';
V1_state = V1_state(:).';
V2_state = V2_state(:).';

switch lower(mode)
    case 'v1_then_v2'
        states = [V1_state; V2_state];
    case 'v2_then_v1'
        states = [V2_state; V1_state];
    case 'v2_split'
        states = [V2_state; V1_state; V2_state];
    case 'v1_split'
        states = [V1_state; V2_state; V1_state];
    otherwise
        error('dual_sequence_transition:UnknownDualSequenceMode', ...
            'Unknown dual sequence mode %s.', mode);
end

adjacent = sum(abs(prev_state - states(1, :)));
within = 0;
for k = 2:size(states, 1)
    within = within + sum(abs(states(k - 1, :) - states(k, :)));
end

out.mode = mode;
out.adjacent_transition = adjacent;
out.within_cycle_transition = within;
out.total_transition = adjacent + within;
out.final_switching_state = states(end, :);
end
