function p = params()
% PARAMS  Every fixed constant in the readout model, in one struct.
%
%   p = params();   then use p.Rf, p.Cm, ... everywhere else.
%
% Nothing in here changes while a simulation runs (drift_params.m makes a
% drifted copy of a few values each block). run_sim.m may overwrite a
% few fields (method, temperature profile, gain) before calling simulate().
%
% Where values come from is written next to each one. "ESTIMATE" means it is
% a guess that should be replaced by a measurement.

%% ---------------- Fork (quartz tuning fork, motional branch) ----------------
% Source: 32.768 kHz watch-crystal datasheet (VT200F-6PF20PPM), room
% temperature, in vacuum. The BVD model (Butterworth-Van Dyke) treats the fork
% as Rm-Lm-Cm in series (the "motional branch") with C0 in parallel.

p.f0_nom = 32768;                        % Hz, nominal resonance (datasheet)
p.Cm     = 2.0e-15;                      % F, motional capacitance C1 (datasheet)
p.C0     = 0.9e-12;                      % F, shunt capacitance C0 (datasheet)
p.Lm0    = 1/((2*pi*p.f0_nom)^2*p.Cm);   % H, about 11.8 kH

% Helium mass loading: liquid He moving with the tines adds mass, which
% raises Lm and lowers f0 (Blaauwgeers et al. 2007, J. Low Temp. Phys. 146).
% Two parts:
%   1. mass_load: fluid pushed aside by the tines. Depends only on the helium
%      density, which is nearly constant below 30 mK, so it is a fixed offset.
%      Set to 0 for now. Example: 0.01 means Lm is 1% higher than in vacuum.
%   2. visc_mass: fluid dragged along in the viscous boundary layer. This one
%      changes with temperature (see fork_params.m). 1 = on, 0 = off.
p.mass_load = 0.0;
p.visc_mass = 1;

%% ---------------- Helium damping law (width vs temperature) ----------------
% In normal liquid He the resonance width grows as the temperature drops,
% because viscosity goes as 1/T^2 (Fermi liquid) and the fork's damping goes
% roughly as sqrt(viscosity). zonk read a straight line off the 0 bar plot in
% Blaauwgeers et al. 2007:
%       width = He_A/T + He_B
% PLACEHOLDER: replace with a fit to real fork data when it exists.
p.He_A = 2.14;     % Hz*K  (gives 214 Hz at 10 mK)
p.He_B = 0;        % Hz    (about 25 Hz at 29 bar)

%% ---------------- Cryostat wiring and C0 cancellation ----------------
% ESTIMATES, to be measured on the real fridge wiring.
p.C_cable = 350e-12;            % F, cable capacitance from sense line to ground
p.Cx      = 1.0e-12;            % F, drive-to-sense crosstalk capacitance
p.Cc      = p.C0 + p.Cx;        % F, cancellation capacitor (driven by inverted drive)
% After cancellation only the mismatch dC is left. It leaks drive straight into
% the TIA as i = dC*dV/dt. Sweep this +/-0.5 pF to see how much it matters.
p.dC      = 0;                  % F

%% ---------------- Drive ----------------
p.Vd = 1e-3;                    % V, drive amplitude per tone (about 1 mV, from the
                                %    readout architecture; keeps the fork linear)

%% ---------------- Transimpedance amplifier (TIA) ----------------
% Values match the LTspice front-end model.
p.Rf  = 500e3;                  % Ohm, feedback resistor (chosen in LTspice)
p.GBW = 18e6;                   % Hz, op-amp gain-bandwidth (LTC6240 datasheet)
p.Cin = p.C_cable + p.C0 + p.Cx + p.Cc;     % F, total capacitance at the TIA input
% Minimum feedback capacitor for a stable TIA (standard result, e.g.
% Graeme, "Photodiode Amplifiers", 1996):  Cf >= sqrt(Cin/(2*pi*Rf*GBW))
p.Cf_min = sqrt(p.Cin/(2*pi*p.Rf*p.GBW));
p.Cf  = 1.5*p.Cf_min;           % F, 50% margin
p.i_n = 0.6e-12;                % A/rtHz, input-referred current noise (LTspice .noise)

%% ---------------- Gain stage (PGA) and ADC ----------------
p.G_list = [10 100 1000 10000]; % available PGA gains. run_sim picks one.
p.G      = 1000;                % default gain (overwritten by pick_gain in simulate)
p.nbits  = 16;                  % ADC resolution, bits (architecture: >=16 bit)
p.Vfs    = 2.0;                 % V, ADC full-scale range (+/-1 V)
p.LSB    = p.Vfs/2^p.nbits;     % V, one ADC step

%% ---------------- Sampling and timing ----------------
p.fs      = 500e3;              % Hz, sample rate (about 15 samples per 32.8 kHz cycle)
p.dt      = 1/p.fs;             % s
p.T_block = 10e-3;              % s, one loop block. The tracker acts once per block.
p.N_block = round(p.T_block*p.fs);   % samples per block (5000)
p.T_run   = 600;                % s, total simulated time (10 min)
p.Nblocks = round(p.T_run/p.T_block);

%% ---------------- Discrete TIA filter ----------------
% Continuous TIA:  Vout/Iin = -Rf/(1 + s*Rf*Cf). tia_filter.m turns it into a
% digital filter we can run with filter(). drift_params.m rebuilds it every
% block when Rf and Cf drift.
[p.bT, p.aT] = tia_filter(p.Rf, p.Cf, p.dt);

%% ---------------- Electronics temperature drift ----------------
% The readout box sits at room temperature. As it warms up after power-on,
% every part value changes by (temperature coefficient) x (temperature rise).
% drift_params.m applies these every block. This is what slowly breaks the
% PLL's calibration: its width comes from the signal amplitude, so any gain
% change looks like a temperature change, and any phase change moves its lock.
% Signs are unknown (parts can go either way), so all are taken as worst case
% in the same direction.
p.drift.on      = 1;            % 1 = apply drift, 0 = ideal electronics
p.drift.dT_warm = 10;           % K, box temperature rise after power-on (ESTIMATE:
                                %    typical for a closed box dissipating a few W)
p.drift.tau     = 15*60;        % s, warm-up time constant (ESTIMATE)
p.drift.tc_Rf   = 25e-6;        % 1/K, thin-film resistor, +/-25 ppm/K grade
                                %    (e.g. Vishay TNPW e3 datasheet)
p.drift.tc_Cf   = 30e-6;        % 1/K, C0G/NP0 capacitor, 0 +/- 30 ppm/K (EIA Class I limit)
p.drift.tc_G    = 10e-6;        % 1/K, PGA gain drift (AD8253 datasheet gain-drift
                                %    spec; VERIFY the value for the gain used)
p.drift.tc_ref  = 2e-6;         % 1/K, ADC reference drift (ADR4550 B grade, VERIFY)
p.drift.tc_Vd   = 50e-6;        % 1/K, drive amplitude drift: DDS DAC full scale plus
                                %    level-setting parts (ESTIMATE, check AD9832 datasheet)

%% ---------------- Temperature profile ----------------
% The "true" fridge temperature for every block. run_sim.m can replace this.
% Default: hold 30 mK for the first 10 s (so every tracker can find the
% resonance), then cool linearly to 5 mK by the end of the run.
p.t_blk  = (0:p.Nblocks-1)*p.T_block;          % s, start time of each block
p.T_hold = 10;                                  % s
p.T_true = interp1([0 p.T_hold p.T_run], [30e-3 30e-3 5e-3], p.t_blk);

%% ---------------- Random seed ----------------
p.seed = 1;                     % same noise every run, so methods compare fairly
end
