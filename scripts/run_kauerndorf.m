%% Flood frequency analysis: Schorgast at Kauerndorf (gauge 24117008)
% Run from the repository root folder.
addpath(fileparts(mfilename('fullpath')));   % lets MATLAB find the function in /scripts

res = flood_frequency_analysis('data/raw/kauerndorf_daily.csv', 'StartYear', 1979);

fprintf('Excluded hydrological years:\n');
disp(res.yearInfo(~res.yearInfo.Used, :))
fprintf('Hydrological years used: %d\n', height(res.annualMax));
fprintf('GEV shape k = %.3f\n', res.gev.k);
disp(res.returnLevels)

% Official LfU values for the default return periods (2, 5, 10, 20, 50, 100 years)
Qofficial = [40 57 70 82 98 110]';

if ~exist('results', 'dir'), mkdir('results'); end
writetable(res.returnLevels, 'results/return_levels.csv');
writetable(res.annualMax,    'results/annual_maxima.csv');

%% Figure 1: annual maxima
figure;
bar(res.annualMax.HydroYear, res.annualMax.Qmax);
xlabel('Hydrological year'); ylabel('Annual maximum discharge (m^3/s)');
title('Annual maximum discharge, Kauerndorf gauge (Schorgast)'); grid on;
exportgraphics(gcf, 'figures/annual_maxima.png', 'Resolution', 300);

%% Figure 2: flood frequency curve
T  = res.returnLevels.T_years;
yT = -log(-log(1 - 1./T));
Qs = sort(res.annualMax.Qmax);
n  = numel(Qs);
yEmp  = -log(-log((1:n)' / (n+1)));
yLine = linspace(min(yEmp), max(yT), 100);

figure;
plot(yEmp, Qs, 'o', 'MarkerFaceColor', [0.2 0.4 0.7]); hold on;
plot(yLine, res.gumbel.u + res.gumbel.alpha * yLine, 'r-', 'LineWidth', 1.5);
plot(yLine, gevinv(exp(-exp(-yLine)), res.gev.k, res.gev.sigma, res.gev.mu), 'b-', 'LineWidth', 1.5);
plot(yT, Qofficial, 'ks', 'MarkerFaceColor', 'k');
xticks(yT); xticklabels(string(T));
xlabel('Return period (years)'); ylabel('Annual maximum discharge (m^3/s)');
title('Flood frequency, Kauerndorf gauge (Schorgast): Gumbel vs GEV');
legend('Observed annual maxima', 'Gumbel', 'GEV', 'Official LfU', 'Location', 'northwest');
grid on;
exportgraphics(gcf, 'figures/flood_frequency_gumbel_gev.png', 'Resolution', 300);

%% Figure 3: bootstrap uncertainty of HQ100
figure;
edges = 50:5:300;
histogram(res.bootstrap.Gumbel(:, end), edges, 'FaceAlpha', 0.6); hold on;
histogram(res.bootstrap.GEV(:, end),    edges, 'FaceAlpha', 0.6);
xline(110, 'k--', 'Official LfU', 'LineWidth', 1.5);
xlim([50 300]);
xlabel('HQ100 (m^3/s)'); ylabel('Number of bootstrap samples');
title('Uncertainty of HQ100, Kauerndorf gauge (1000 bootstrap samples)');
legend('Gumbel', 'GEV', 'Location', 'northeast'); grid on;
fprintf('GEV samples above 300 m3/s (not shown): %d\n', sum(res.bootstrap.GEV(:, end) > 300));
exportgraphics(gcf, 'figures/hq100_bootstrap.png', 'Resolution', 300);