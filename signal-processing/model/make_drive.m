function [v, ph, ph_end] = make_drive(f, ph0, p)
% MAKE_DRIVE  Drive voltage for one block: one or two tones, phase-continuous.
%
%   f    row of tone frequencies in Hz (1 tone for VNA and PLL, 2 for DFRT)
%   ph0  phase of each tone at the start of the block (rad), carried over
%
%   v      drive voltage, N_block x 1
%   ph     phase of every tone at every sample, N_block x ntones. The lock-in
%          uses this as its reference, so it measures the fork's response
%          relative to exactly what was sent.
%   ph_end phase of each tone at the start of the next block
%
% Each tone is  Vd*cos(phase). Keeping the phase continuous across blocks means
% a frequency change does not cause a jump, just like a real DDS.

    n  = (0:p.N_block-1).';            % sample index within the block
    ph = ph0 + 2*pi*(n*p.dt)*f;        % N x ntones (implicit expansion)
    ph_end = mod(ph0 + 2*pi*p.N_block*p.dt*f, 2*pi);   % keep the numbers small

    v = p.Vd*sum(cos(ph), 2);          % add the tones together
end
