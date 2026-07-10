function states = switching_state_table()
%SWITCHING_STATE_TABLE Paper-indexed states u0..u7 as rows.
states = [
    0 0 0;
    0 0 1;
    0 1 0;
    0 1 1;
    1 0 0;
    1 0 1;
    1 1 0;
    1 1 1
];
end
