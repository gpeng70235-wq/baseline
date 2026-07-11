function all_outputs = run_all_cases()
%RUN_ALL_CASES Run all configured reproduction cases.
initialize_paths();
cases = test_cases();
all_outputs = struct();
for k = 1:numel(cases)
    all_outputs.(cases(k).name) = run_single_case(cases(k).name, 'both');
end
fprintf('All configured cases completed.\n');
end
