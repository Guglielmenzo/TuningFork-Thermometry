function [f0, width, A_peak, phi_ref, ok, B] = lorentz_fit(f, Z, Bn_known)
% LORENTZ_FIT  Find the resonance and the C0 leakage from a frequency sweep.
%
%   f   sweep frequencies (Hz)
%   Z   lock-in output at each frequency as a complex number, X + 1j*Y
%   Bn_known  (optional) leakage per Hz, already measured. If given, it is
%             subtracted first and only the fork is fitted, which is much
%             less noisy than fitting the leakage again every sweep.
%
%   f0, width        resonance frequency and width (Hz)
%   A_peak, phi_ref  amplitude and phase of the FORK part at f0 (leakage removed)
%   B                the leakage (background) as a complex number, at mean(f).
%                    At another frequency it is B*f/mean(f).
%
% What the lock-in sees is the fork's Lorentzian plus a leakage background
% (current through the C0 cancellation mismatch, i = dC*dV/dt):
%       Z(f) = B + K / (1 + 1j*x),     x = 2*(f - f0)/width
% Leakage through a capacitor grows in proportion to f (i = 1j*2*pi*f*dC*V),
% so the data are first multiplied by fc/f. That makes B exactly constant
% (B is then the leakage at fc = mean(f)). It also tilts the fork part by
% a few percent across the sweep, which costs far less accuracy than
% ignoring the leakage slope (0.5% vs 2.6% width error at 5 mK).
%
% Multiplying out  (Z - B)*(1 + 1j*x) = K  and dividing through by
% (1 - 1j*a*d0) gives an equation that is linear in three complex unknowns
% (with d = f - mean(f), d0 = f0 - mean(f), a = 2/width):
%       Z = c1*(d.*Z) + c2*d + c3
%       c1 = -g,  c2 = g*B,  c3 = K/(1 - 1j*a*d0) + B,  g = 1j*a/(1 - 1j*a*d0)
% so one least-squares solve gives everything back:
%       1/g = -d0 - 1j/a   ->   d0 = -real(1/g),  width = 2/a = -2*imag(1/g)
%       B = c2/g,          K = (c3 - B)*(1 - 1j*a*d0)
% With no leakage (B = 0) this is the same as saying 1/Z is a straight line.
%
% Fitting the leakage adds unknowns, so a single sweep is noisier. The VNA
% tracker therefore measures it in the first few sweeps (high signal at
% start-up), then holds it fixed and passes it in as Bn_known.
%
% Weighting: the noise in each equation is the noise on Z times |1 - c1*d|,
% which is large far from the peak. The fit is done twice, and the second
% pass divides each equation by |1 - c1*d| from the first.

    fc = mean(f);                      % fit around the sweep center, because
    d  = f(:) - fc;                    % numbers near 32768 lose precision

    if nargin >= 3 && ~isempty(Bn_known)
        % ---- Leakage already known: subtract it, then fit the fork alone.
        % With no leakage the fork is a pure Lorentzian, so 1/Z is a
        % straight line in f:  1/Z = a + b*d, and  a/b = -d0 - 1j*width/2.
        Zc = Z(:) - Bn_known*f(:);
        y  = 1./Zc;
        M  = [ones(size(d)), d];
        w  = abs(Zc).^2;               % pass 1 weights from the data
        ab = (M.*w) \ (y.*w);
        w  = 1./abs(M*ab).^2;          % pass 2 weights from the fitted curve
        ab = (M.*w) \ (y.*w);
        r       = ab(1)/ab(2);
        d0      = -real(r);
        f0      = fc + d0;
        width   = -2*imag(r);
        Zpk     = 1/(ab(1) + ab(2)*d0);
        A_peak  = abs(Zpk);
        phi_ref = angle(Zpk);
        B       = Bn_known*fc;
    else
        % ---- Leakage unknown: fit it together with the fork.
        Z  = Z(:).*(fc./f(:));         % divide out the leakage's f slope
        M  = [d.*Z, d, ones(size(d))];
        w  = ones(size(d));            % pass 1: equal weights
        for pass = 1:2
            c = (M.*w) \ (Z.*w);       % complex weighted least squares
            w = 1./abs(1 - c(1)*d);    % pass 2 weights
        end
        g       = -c(1);
        d0      = -real(1/g);
        width   = -2*imag(1/g);
        a       = 2/width;
        f0      = fc + d0;
        B       = c(2)/g;
        K       = (c(3) - B)*(1 - 1j*a*d0)*(f0/fc);   % fork at f0, leakage removed
        A_peak  = abs(K);
        phi_ref = angle(K);
    end

    ok = isfinite(width) && width > 0;
    if ~ok
        f0 = NaN; width = NaN; A_peak = NaN; phi_ref = NaN; B = NaN;
    end
end
