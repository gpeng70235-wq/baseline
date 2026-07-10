function control = control_params()
%CONTROL_PARAMS Shared control parameters for all controllers.
control.lambda = 0.5;
control.id_ref = 0;
control.current_limit = 18;

% Engineering assumptions. Shared by conventional and Wu controllers.
control.speed_kp = 0.8;
control.speed_ki = 20.0;
control.speed_integrator_limit = control.current_limit;

control.initial_previous_vector_index = 0;
control.initial_previous_switching_state = [0 0 0];
control.initial_previous_voltage_dq = [0; 0];
control.duration_denominator_tolerance = 1e-12;

% C-DVMPC baseline alignment. The conventional baseline is interpreted as
% selecting a vector pair from the two individual Eq. (6) costs, then using
% Eq. (8) for the duty split.
control.c_dvmpc_selection_mode = 'sum_individual_costs';
control.c_dvmpc_order_mode = 'enumerated';

% Current best Wu/P-DVMPC reproduction variant from the algorithm-alignment
% sweep. This keeps the paper burden of 8 + 3 = 11 cost evaluations.
control.wu_prediction_error_mode = 'v1_minus_sample';
control.wu_first_selection_mode = 'total_cost';
control.wu_second_error_model = 'delta_voltage_with_c';
control.wu_duration_g1_mode = 'total_cost';
control.wu_duration_formula_mode = 'inverse_cost';
control.wu_duration_g2_scale = 12.0;
control.prediction_voltage_angle_mode = 'one_step_ahead';
control.wu_delay_compensation_mode = 'ignored';
end
