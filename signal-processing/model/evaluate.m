function res = evaluate(log, p)
% EVALUATE  Compare estimated and true temperature, print results, plot.
%
%   res = evaluate(log, p)
%
% Reports:
%   - time to the first valid reading
%   - average time between new readings (target: under 30 s)
%   - mean and RMS error of T_est - T_true (mK) in temperature bands
%     (target: +/-1 mK). The first p.T_hold seconds are skipped, since
%     that is where the trackers are still finding the resonance.
%     Mean error = bias (drift, calibration). RMS includes noise too.

    err_mK = (log.T_est - log.T_true)*1e3;
    t = log.t;
    T_mK = log.T_true*1e3;

    res.method = log.method;
    i_first = find(~isnan(log.T_est), 1);
    res.t_first = t(i_first);
    t_new = t(log.new);
    res.update_interval = mean(diff(t_new));   % includes the start-up sweeps

    fprintf('\n=== %s ===\n', upper(log.method));
    fprintf('First valid reading: %.2f s\n', res.t_first);
    fprintf('Average update interval: %.3f s\n', res.update_interval);

    % ---- Error in temperature bands ----
    edges = [5 7 10 15 20 30];                 % mK
    use   = t >= p.T_hold & ~isnan(err_mK);
    res.bands = [];
    for j = 1:numel(edges) - 1
        in = use & T_mK >= edges(j) & T_mK <= edges(j+1);
        if ~any(in), continue; end
        B.lo = edges(j);  B.hi = edges(j+1);
        B.mean_mK = mean(err_mK(in));
        B.rms_mK  = sqrt(mean(err_mK(in).^2));
        res.bands = [res.bands, B];
        fprintf('%4.0f-%2.0f mK: error mean %+6.3f mK, RMS %6.3f mK\n', ...
                B.lo, B.hi, B.mean_mK, B.rms_mK);
    end

    % ---- Plots ----
    figure('Name', upper(log.method));
    subplot(4,1,1);
    plot(t, T_mK, 'k', t, log.T_est*1e3, 'b');
    ylabel('T (mK)'); legend('true', 'estimate', 'Location', 'northeast'); grid on;
    title([upper(log.method) ' tracker']);

    subplot(4,1,2);
    % Raw error (noise) plus a 10 s moving average (drift). The average
    % hides the block-to-block scatter, so any slow bias becomes visible.
    n10 = round(10/p.T_block);
    plot(t, err_mK, 'Color', [0.6 0.7 1]); hold on;
    plot(t, movmean(err_mK, n10, 'omitnan'), 'k', 'LineWidth', 1.5);
    plot(t([1 end]), [1 1], 'r--', t([1 end]), [-1 -1], 'r--'); hold off;
    ylabel('error (mK)'); ylim([-3 3]); grid on;

    subplot(4,1,3);
    plot(t, log.f_drive - p.f0_nom, 'Color', [0.6 0.6 0.6]); hold on;
    plot(t, log.f0_true - p.f0_nom, 'k', t, log.f0_est - p.f0_nom, 'b--'); hold off;
    ylabel('f - 32768 (Hz)'); ylim([-400 200]); grid on;
    legend('drive', 'true f0', 'f0 estimate', 'Location', 'northeast');

    subplot(4,1,4);
    plot(t, log.dTe, 'r');
    ylabel('box warm-up (K)'); xlabel('time (s)'); grid on;
end
