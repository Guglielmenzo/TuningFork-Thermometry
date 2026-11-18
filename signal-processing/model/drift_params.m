function [pk, dTe] = drift_params(p, t)
% DRIFT_PARAMS  Copy of p with the room-temperature electronics drifted to time t.
%
%   [pk, dTe] = drift_params(p, t)
%
%   pk   same as p, but with Rf, Cf, G and Vd changed for this block
%   dTe  how much the readout box has warmed up so far (K)
%
% The box warms up after power-on like any object heated at constant power:
%       dTe(t) = dT_warm*(1 - exp(-t/tau))
% Each part then changes by its temperature coefficient (datasheet value):
%       value = value0*(1 + tc*dTe)
% Effect on the signal chain:
%   Rf, Cf  -> TIA gain (Rf) and TIA phase (pole at 1/(2*pi*Rf*Cf))
%   G       -> PGA gain
%   ref     -> ADC reference. A higher reference makes the same voltage read
%              smaller, so it divides the gain.
%   Vd      -> drive amplitude
% The trackers never see pk. They only see what the ADC reads, like the
% real firmware.

    pk  = p;
    dTe = 0;
    if ~p.drift.on, return; end

    d   = p.drift;
    dTe = d.dT_warm*(1 - exp(-t/d.tau));

    pk.Rf = p.Rf*(1 + d.tc_Rf*dTe);
    pk.Cf = p.Cf*(1 + d.tc_Cf*dTe);
    pk.G  = p.G *(1 + d.tc_G *dTe)/(1 + d.tc_ref*dTe);
    pk.Vd = p.Vd*(1 + d.tc_Vd*dTe);
    [pk.bT, pk.aT] = tia_filter(pk.Rf, pk.Cf, p.dt);
end
