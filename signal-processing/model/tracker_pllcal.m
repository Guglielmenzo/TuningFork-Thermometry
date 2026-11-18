function [drive, s] = tracker_pllcal(s, lock, p)
% TRACKER_PLLCAL  PLL that recalibrates itself with a VNA sweep every so often.
%
% Same lock as tracker_pll.m (see there for the equations):
%   - frequency error  f0 - f = (phi - phi_ref)*width/2, corrected each block
%   - width from amplitude  width = (width*A)_cal / A
%   - C0 leakage measured in the sweeps and subtracted from every reading
%
% The plain PLL calibrates once at start-up, so anything that changes the
% amplitude or phase afterwards (Lm growing on cooling, electronics drift)
% stays in every reading. This version stops every recal_period seconds,
% runs one VNA sweep around the current peak, and folds the result into the
% calibration:
%       cal = (1 - w_recal)*cal + w_recal*new
% A sweep is noisy, so each one only gets weight w_recal. That keeps the
% calibration from jumping around, at the cost of following changes more
% slowly (it takes about 1/w_recal sweeps to catch up).
%
% The trade-off to explore: frequent, short sweeps follow drift but add
% noise; rare, long sweeps add little noise but let drift build up. The
% temperature reading is held while a sweep runs.

    % ---------------- Settings ----------------
    Kp           = 0.5;    % fraction of the frequency error corrected each block
    tau_lock     = 2e-3;   % s, lock-in time constant
    n_avg        = 10;     % blocks of smoothing on the width (100 ms)
    n_cal        = 4;      % start-up sweeps averaged for the first calibration
    recal_period = 60;     % s between recalibration sweeps
    w_recal      = 0.25;   % weight of each recalibration sweep
    n_meas_recal = 8;      % blocks averaged per sweep point during a recal
                           % (4x the normal 2, so half the noise; the sweep
                           % takes about 3 s instead of 1.5 s)

    if isempty(s)
        s.mode = 'acquire';
        [drive, s.vna] = tracker_vna([], [], p);
        s.f0 = NaN;  s.width = NaN;  s.new_reading = false;
        s.cal_wA = 0;  s.cal_phi = 0;
        return
    end

    s.new_reading = false;

    switch s.mode
        case 'acquire'
            % Start-up: same as tracker_pll.m
            [drive, s.vna] = tracker_vna(s.vna, lock, p);
            if s.vna.new_reading
                s.f0 = s.vna.f0;  s.width = s.vna.width;  s.new_reading = true;
                if s.vna.sweeps_done >= 2
                    s.cal_wA  = s.cal_wA  + s.vna.width*s.vna.A_peak;
                    s.cal_phi = s.cal_phi + exp(1j*s.vna.phi_ref);
                end
            end
            if s.vna.sweeps_done >= 1 + n_cal
                s.f       = s.vna.f0;
                s.phi_ref = angle(s.cal_phi);
                s.wA_cal  = s.cal_wA/n_cal;
                s.Bn      = s.vna.Bn;      % leakage per Hz, measured by the sweeps
                s.wait    = 2;
                s.n_since = 0;             % blocks since the last calibration
                s.mode    = 'track';
            else
                return
            end

        case 'recal'
            % One sweep around the current peak. The reading is held meanwhile.
            [drive, s.vna] = tracker_vna(s.vna, lock, p);
            if s.vna.new_reading
                wA_new    = s.vna.width*s.vna.A_peak;
                s.wA_cal  = (1 - w_recal)*s.wA_cal + w_recal*wA_new;
                % Blend the phase as unit vectors so +/-180 deg is harmless
                s.phi_ref = angle((1 - w_recal)*exp(1j*s.phi_ref) + w_recal*exp(1j*s.vna.phi_ref));
                s.f       = s.vna.f0;      % restart the lock on the fitted peak
                s.wait    = 2;
                s.n_since = 0;
                s.mode    = 'track';
            else
                return
            end

        case 'track'
            % Locked: same as tracker_pll.m
            if s.wait > 0
                s.wait = s.wait - 1;
            else
                Zf  = lock.X(1) + 1j*lock.Y(1) - s.Bn*s.f;   % leakage removed
                A   = abs(Zf);
                phi = angle(Zf);
                e   = angle(exp(1j*(phi - s.phi_ref)));
                s.f = s.f + Kp*e*s.width/2;

                s.width = s.width + (s.wA_cal/A - s.width)/n_avg;
                s.f0    = s.f;
                s.new_reading = true;
            end

            % Time to recalibrate?
            s.n_since = s.n_since + 1;
            if s.n_since*p.T_block >= recal_period
                s.mode = 'recal';
                [drive, s.vna] = tracker_vna([], [], p, s.f, s.width, n_meas_recal, s.Bn);
                return
            end
    end

    drive.f = s.f;
    drive.tau_lockin = tau_lock;
end
