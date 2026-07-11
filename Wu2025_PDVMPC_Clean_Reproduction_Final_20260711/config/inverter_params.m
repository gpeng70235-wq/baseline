function inverter = inverter_params()
%INVERTER_PARAMS Two-level VSI parameters.
% The paper gives a 380 V motor rating but not the dc-link voltage. A 380 V
% dc link is the best combined figure/full-performance fit in the recorded
% prediction-error interpretation sweep.
inverter.Vdc = 380;
end
