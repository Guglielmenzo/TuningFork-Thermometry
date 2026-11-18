function [bT, aT] = tia_filter(Rf, Cf, dt)
% TIA_FILTER  Digital version of the TIA:  Vout/Iin = -Rf/(1 + s*Rf*Cf).
%
% A first-order low-pass sampled with a zero-order hold (the same thing
% c2d(..., 'zoh') gives) works like an RC circuit charging each step:
%       y[n] = a*y[n-1] - Rf*(1 - a)*x[n-1],    a = exp(-dt/(Rf*Cf))
% Written out by hand so it is fast enough to rebuild every block.

    a  = exp(-dt/(Rf*Cf));
    bT = [0, -Rf*(1 - a)];
    aT = [1, -a];
end
