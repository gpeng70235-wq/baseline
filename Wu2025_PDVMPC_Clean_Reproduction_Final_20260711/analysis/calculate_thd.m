function [thd_percent, info] = calculate_thd(signal, Ts, fundamental_hz, options)
%CALCULATE_THD Cycle-aware phase-current THD estimate.
%
% This repair-pass implementation avoids reporting misleading FFT-bin THD when
% the available window contains too few fundamental cycles. For valid windows it
% estimates harmonic amplitudes by least-squares projection at integer harmonic
% frequencies of the supplied fundamental.
if nargin < 4 || isempty(options)
    options = struct();
end
if ~isfield(options, 'min_cycles'), options.min_cycles = 2; end
if ~isfield(options, 'max_harmonic'), options.max_harmonic = 40; end

signal = signal(:);
signal = signal(isfinite(signal));

info.method = 'cycle_checked_least_squares_harmonic_projection';
info.status = 'UNSET';
info.sample_count = numel(signal);
info.fundamental_hz = fundamental_hz;
info.window_duration_s = NaN;
info.cycles = NaN;
info.harmonics_used = 0;

if numel(signal) < 16 || fundamental_hz <= 0 || ~isfinite(fundamental_hz) || Ts <= 0
    thd_percent = NaN;
    info.status = 'INVALID_INPUT';
    return;
end

n = numel(signal);
t = (0:n-1).' * Ts;
info.window_duration_s = n * Ts;
info.cycles = info.window_duration_s * fundamental_hz;

if info.cycles < options.min_cycles
    thd_percent = NaN;
    info.status = 'INSUFFICIENT_FUNDAMENTAL_CYCLES';
    return;
end

nyquist_hz = 0.5 / Ts;
max_h = min(options.max_harmonic, floor(nyquist_hz / fundamental_hz));
if max_h < 2
    thd_percent = NaN;
    info.status = 'NO_HARMONICS_BELOW_NYQUIST';
    return;
end

% Keep the least-squares system well determined.
max_columns = floor((n - 1) / 2);
max_h = min(max_h, max(1, floor((max_columns - 1) / 2)));
if max_h < 2
    thd_percent = NaN;
    info.status = 'WINDOW_TOO_SHORT_FOR_HARMONIC_FIT';
    return;
end

X = ones(n, 1);
for h = 1:max_h
    X = [X, sin(2*pi*h*fundamental_hz*t), cos(2*pi*h*fundamental_hz*t)]; %#ok<AGROW>
end

coeff = X \ signal;
amp = zeros(max_h, 1);
for h = 1:max_h
    s_coeff = coeff(2*h);
    c_coeff = coeff(2*h + 1);
    amp(h) = hypot(s_coeff, c_coeff);
end

fundamental_amp = amp(1);
if fundamental_amp <= eps
    thd_percent = NaN;
    info.status = 'ZERO_FUNDAMENTAL';
    return;
end

distortion_rms = sqrt(sum((amp(2:end) / sqrt(2)).^2));
fundamental_rms = fundamental_amp / sqrt(2);
thd_percent = 100 * distortion_rms / fundamental_rms;

info.status = 'OK';
info.harmonics_used = max_h;
end
