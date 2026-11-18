% COMPARE_METHODS  Run all four trackers on the same fork, noise and
% temperature profile, then print a table and overlay the errors.

clear; close all;

p = params();
methods = {'vna', 'pll', 'pllcal', 'dfrt'};

for i = 1:numel(methods)
    logs{i} = simulate(methods{i}, p);
    res(i)  = evaluate(logs{i}, p);
end

% ---- Summary table: mean / RMS error in each temperature band ----
fprintf('\n%-6s %9s %10s', 'method', 'first(s)', 'update(s)');
for B = res(1).bands, fprintf('   %2d-%2d mK mean/RMS', B.lo, B.hi); end
fprintf('\n');
for i = 1:numel(res)
    fprintf('%-6s %9.2f %10.3f', upper(res(i).method), res(i).t_first, res(i).update_interval);
    for B = res(i).bands, fprintf('   %+7.3f / %5.3f   ', B.mean_mK, B.rms_mK); end
    fprintf('\n');
end

% ---- Overlay of the 10 s averaged temperature error (drift) ----
% Averaging over 10 s removes most of the noise, so what is left is the
% slow bias each method builds up. This is where recalibration should help.
figure('Name', 'All methods: drift');
n10 = round(10/p.T_block);
hold on;
for i = 1:numel(logs)
    e = (logs{i}.T_est - logs{i}.T_true)*1e3;
    plot(logs{i}.t, movmean(e, n10, 'omitnan'), 'LineWidth', 1.5);
end
plot(p.t_blk([1 end]), [0 0], 'k:');
hold off; grid on; ylim([-0.5 0.5]);
xlabel('time (s)'); ylabel('10 s average of T_{est} - T_{true} (mK)');
legend(upper(methods), 'Location', 'best');
