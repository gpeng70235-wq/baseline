function out = calculate_switching_frequency(t, switch_transition)
%CALCULATE_SWITCHING_FREQUENCY Average switching activity.
t = t(:);
switch_transition = switch_transition(:);
mask = isfinite(t) & isfinite(switch_transition);
t = t(mask);
switch_transition = switch_transition(mask);

if numel(t) < 2
    out.transition_per_second = NaN;
    out.average_leg_switching_frequency_Hz = NaN;
    out.paper_equivalent_switching_frequency_Hz = NaN;
    return;
end

duration = t(end) - t(1);
if duration <= 0
    out.transition_per_second = NaN;
    out.average_leg_switching_frequency_Hz = NaN;
    out.paper_equivalent_switching_frequency_Hz = NaN;
    return;
end

total_transitions = sum(switch_transition);
out.transition_per_second = total_transitions / duration;
out.average_leg_switching_frequency_Hz = total_transitions / (duration * 3);
% Wu Fig. 15 counts semiconductor commutations and reports a switching
% cycle per two commutations. Keep this beside the per-leg engineering rate.
out.paper_equivalent_switching_frequency_Hz = total_transitions / (duration * 2);
end
