function report = validate_wu2025_core_config(control, sim)
%VALIDATE_WU2025_CORE_CONFIG Guard the paper-strict Wu 2025 algorithm path.
requirements = {
    'lambda', control.lambda, 0.5, 'Paper experimental setting for (15)';
    'wu_prediction_error_mode', control.wu_prediction_error_mode, 'recorded_prediction_minus_sample', 'Equation (9) error recorded when the next cycle arrives';
    'wu_first_selection_mode', control.wu_first_selection_mode, 'total_cost', 'Equation (15)';
    'wu_second_error_model', control.wu_second_error_model, 'affine_c', 'Equation (11)';
    'wu_duration_g1_mode', control.wu_duration_g1_mode, 'tracking_cost', 'Equation (8) uses the first-vector Eq. (6) current cost';
    'wu_duration_formula_mode', control.wu_duration_formula_mode, 'inverse_cost', 'Equation (8)';
    'wu_duration_g2_scale', control.wu_duration_g2_scale, 1.0, 'Equation (8), no extra scaling';
    'wu_delay_compensation_mode', control.wu_delay_compensation_mode, 'ignored', 'Midpoint sampling statement';
    'prediction_voltage_angle_mode', control.prediction_voltage_angle_mode, 'two_step_ahead', 'Equation (5) two-step prediction horizon';
    'dual_application_mode', sim.dual_application_mode, 'piecewise', 'Physical dual-vector application';
    'dual_sequence_mode', sim.dual_sequence_mode, 'v1_then_v2', 'One within-cycle switching-state change';
    'dual_timing_mode', sim.dual_timing_mode, 'sample_to_sample', 'Selected after midpoint-PWM timing A/B validation';
    'Ts_control', sim.Ts_control, 1e-4, '10 kHz sampling frequency'
};

violations = strings(0, 1);
audit_rows = cell(size(requirements, 1), 5);
for k = 1:size(requirements, 1)
    name = requirements{k, 1};
    actual = requirements{k, 2};
    expected = requirements{k, 3};
    source = requirements{k, 4};
    passed = matches_expected(actual, expected);
    audit_rows(k, :) = {name, value_text(expected), value_text(actual), source, passed};
    if ~passed
        violations(end + 1, 1) = sprintf('%s must be %s (%s), got %s', ...
            name, value_text(expected), source, value_text(actual)); %#ok<AGROW>
    end
end

report.pass = isempty(violations);
report.violations = violations;
report.requirement_count = size(requirements, 1);
report.table = cell2table(audit_rows, 'VariableNames', ...
    {'setting', 'expected', 'actual', 'paper_basis', 'pass'});
if ~report.pass
    error('validate_wu2025_core_config:PaperCoreViolation', ...
        'Wu 2025 paper-core configuration violation:\n%s', strjoin(cellstr(violations), '\n'));
end
end

function tf = matches_expected(actual, expected)
if isnumeric(expected)
    tf = isnumeric(actual) && isscalar(actual) && isfinite(actual) && ...
        abs(actual - expected) <= max(1e-12, 100 * eps(abs(expected) + 1));
else
    tf = (ischar(actual) || (isstring(actual) && isscalar(actual))) && ...
        strcmpi(char(actual), char(expected));
end
end

function out = value_text(value)
if isnumeric(value)
    out = sprintf('%.12g', value);
else
    out = char(string(value));
end
end
