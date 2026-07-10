function cases = test_cases()
%TEST_CASES Initial reproduction cases requested for Phase 1.

cases(1) = make_case('smoke', 0.015, 500, 500, inf, 0.5, 0.5, inf);
cases(2) = make_case('nominal_steady_state', 0.08, 1000, 1000, inf, 2.0, 2.0, inf);
cases(3) = make_case('speed_step', 0.08, 500, 1000, 0.03, 1.0, 1.0, inf);
cases(4) = make_case('load_torque_step', 0.08, 1000, 1000, inf, 0.5, 2.0, 0.03);
end

function c = make_case(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
motor = motor_params();
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_initial_rpm;
c.initial_id = 0;
c.initial_iq = torque_to_iq(load_initial, motor);

c.speed_profile.initial_rpm = speed_initial_rpm;
c.speed_profile.final_rpm = speed_final_rpm;
c.speed_profile.step_time = speed_step_time;

c.load_profile.initial_torque = load_initial;
c.load_profile.final_torque = load_final;
c.load_profile.step_time = load_step_time;
end
