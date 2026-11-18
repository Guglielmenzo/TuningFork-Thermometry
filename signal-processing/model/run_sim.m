% RUN_SIM  Run one tracking method and look at the result.
%
% Change the settings below and press Run. All the constants live in
% params.m; anything set here overrides params.m for this run only.

clear; close all;

p = params();

% ---- Choose the tracking method: 'vna', 'pll', 'pllcal' or 'dfrt' ----
method = ['vna'];

% ---- Things worth sweeping (uncomment to try) ----
% p.dC    = 0.1e-12;     % C0 cancellation mismatch (F), about a 1 pF capacitor's tolerance
% p.Vd    = 2e-3;        % drive amplitude (V)
% p.nbits = 12;  p.LSB = p.Vfs/2^p.nbits;   % fewer ADC bits

% p.drift.on  = 0;       % ideal room-temperature electronics
% p.visc_mass = 0;       % turn off the viscous added mass (Lm fixed)

% ---- Temperature profile (one value per block) ----
% Default from params.m: hold 30 mK for 10 s, then cool to 5 mK over 10 min.
% A longer, slower cooldown (1 hour) instead:
% p.T_run = 3600;  p.Nblocks = round(p.T_run/p.T_block);
% p.t_blk = (0:p.Nblocks-1)*p.T_block;
% p.T_true = interp1([0 p.T_hold p.T_run], [30e-3 30e-3 5e-3], p.t_blk);

log = simulate(method, p);
res = evaluate(log, p);
