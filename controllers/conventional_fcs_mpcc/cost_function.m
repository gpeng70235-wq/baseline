function cost = cost_function(reference_current, predicted_current)
%COST_FUNCTION Paper Eq. (6), L1 current tracking cost.
cost = sum(abs(reference_current(:) - predicted_current(:)));
if ~isfinite(cost)
    error('cost_function:NonFiniteCost', 'Current tracking cost is NaN or Inf.');
end
end
