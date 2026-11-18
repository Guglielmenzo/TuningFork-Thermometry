function [Rm, Lm, width] = fork_params(T, p)
% FORK_PARAMS  Motional Rm and Lm of the fork at temperature T (in kelvin).
%
% The fork is a series Rm-Lm-Cm circuit. Helium changes it in two ways:
%   - damping (viscosity) sets the resonance width, and so Rm
%   - added mass raises Lm (Lm is the electrical stand-in for the tine mass)
%
% Width of a series RLC resonance (full width at half power):
%       width = Rm/(2*pi*Lm)        so   Rm = 2*pi*Lm*width
% This is the same as Blaauwgeers et al. 2007, where width = dw/(2*pi) and
% the fork's equivalent R and L are set by its mass and damping.
%
% Viscous added mass (p.visc_mass = 1):
% A body oscillating in a viscous fluid drags a thin boundary layer of fluid
% with it (thickness delta = sqrt(2*eta/(rho*w)), Stokes' second problem,
% Landau & Lifshitz, Fluid Mechanics, section 24). The force from that layer
% has a damping part and an inertial part of EQUAL size. So the extra mass
% m' it adds is tied to the extra damping it adds:
%       m'/m = width_visc/f0
% (equivalently the frequency drops by half the viscous width). Here all of
% the width comes from viscosity (He_B = 0), so:
%       Lm = Lm0*(1 + mass_load + width/f0)
% At 30 mK that is +0.2% (width 71 Hz), at 5 mK +1.3% (width 428 Hz).
% Because the boundary layer thickens as viscosity rises on cooling, Lm
% changes with temperature. The PLL assumes it does not (see tracker_pll.m).

    width = p.He_A./T + p.He_B;        % Hz, helium law from params.m
    Lm    = p.Lm0*(1 + p.mass_load + p.visc_mass*(width - p.He_B)/p.f0_nom);   % H
    Rm    = 2*pi*Lm.*width;            % Ohm
end
