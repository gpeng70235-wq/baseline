function control = control_params()
%CONTROL_PARAMS Shared control parameters for all controllers.
control.lambda = 0.5;
control.id_ref = 0;
control.current_limit = 30;
control.wu_enforce_paper_core = true;

% Engineering assumptions. Shared by conventional and Wu controllers.
control.speed_kp = 0.55;
control.speed_ki = 10.0;
control.speed_integrator_limit = control.current_limit;
control.iq_ref_min = 0;
control.speed_anti_windup_mode = 'tracking';

control.initial_previous_vector_index = 0;
control.initial_previous_switching_state = [0 0 0];
control.initial_previous_voltage_dq = [0; 0];
control.duration_denominator_tolerance = 1e-12;

% C-DVMPC baseline alignment. The conventional baseline is interpreted as
% selecting a vector pair from the two individual Eq. (6) costs, then using
% Eq. (8) for the duty split.
control.c_dvmpc_selection_mode = 'sum_individual_costs';
control.c_dvmpc_order_mode = 'enumerated';

% Wu 2025 paper-strict interpretation of (9)-(15). Keep these values under
% the core guard; only the external speed-loop gains are locally tuned.
control.wu_prediction_error_mode = 'recorded_prediction_minus_sample';
control.wu_first_selection_mode = 'total_cost';
control.wu_second_error_model = 'affine_c';
control.wu_duration_g1_mode = 'tracking_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.wu_duration_g2_scale = 1.0;
control.prediction_voltage_angle_mode = 'two_step_ahead';
control.wu_delay_compensation_mode = 'ignored';
end
