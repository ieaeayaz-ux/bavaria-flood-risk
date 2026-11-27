%% Step 1: Read the data
file = 'data/raw/kauerndorf_daily.csv';

opts = delimitedTextImportOptions('NumVariables', 5);
opts.Delimiter     = ';';            % columns are separated by semicolons
opts.DataLines     = [12 Inf];       % data starts on line 12, read to the end
opts.VariableNames = {'Datum','Mittelwert','Maximum','Minimum','Status'};
opts.VariableTypes = {'datetime','double','double','double','string'};

opts = setvaropts(opts, {'Mittelwert','Maximum','Minimum'}, ...
    'DecimalSeparator', ',');   % German decimal comma
opts = setvaropts(opts, 'Datum', 'InputFormat', 'yyyy-MM-dd');

data = readtable(file, opts);
head(data)

%% Step 2: Check for data gaps
% Hydrological year: November and December belong to the next year
data.HydroYear = year(data.Datum) + (month(data.Datum) >= 11);

% Count the days in each hydrological year
counts = groupcounts(data, 'HydroYear');

% Show years with clearly fewer than 365 days
incomplete = counts(counts.GroupCount < 360, :)

%% Step 3: Which months are missing in 2023 and 2024?
for y = [2023 2024]
    sub = data(data.HydroYear == y, :);
    [nDays, monthNr] = groupcounts(month(sub.Datum));
    fprintf('\nHydrological year %d\n', y);
    disp(table(monthNr, nDays, 'VariableNames', {'Month','Days'}))
end


%% Step 4: Keep only complete hydrological years

startYear = 1979;
endYear   = 2025;      % 2021 = same period as the official LfU statistics; 2025 = all available data
keep = (data.HydroYear >= startYear) & (data.HydroYear <= endYear) & (data.HydroYear ~= 2024);
data = data(keep, :);
fprintf('Number of hydrological years used: %d\n', numel(unique(data.HydroYear)));

% Date of the largest flood in the record
[~, i] = max(data.Maximum);
fprintf('Largest flood: %.1f m3/s on %s\n', data.Maximum(i), string(data.Datum(i)));

%% Step 5: Annual maximum series
% Check for empty values in the Maximum column
fprintf('Empty values in Maximum: %d\n', sum(isnan(data.Maximum)));

% One value per hydrological year: the highest daily maximum
annualMax = groupsummary(data, 'HydroYear', 'max', 'Maximum');
annualMax = renamevars(annualMax, 'max_Maximum', 'Qmax');

% Show the three largest floods
top3 = sortrows(annualMax, 'Qmax', 'descend');
disp(top3(1:3, {'HydroYear','Qmax'}))

% Plot and save
figure;
bar(annualMax.HydroYear, annualMax.Qmax);
xlabel('Hydrological year');
ylabel('Annual maximum discharge (m^3/s)');
title('Annual maximum discharge, Kauerndorf gauge (Schorgast)');
grid on;
exportgraphics(gcf, 'figures/annual_maxima.png', 'Resolution', 300);

%% Step 6: Gumbel fit (method of moments)
Q = annualMax.Qmax;          % the 46 annual maxima
n = numel(Q);

% Gumbel parameters from the mean and standard deviation
alpha = sqrt(6) * std(Q) / pi;      % scale: how spread out the floods are
u     = mean(Q) - 0.5772 * alpha;   % location: the "typical" annual flood

% Discharge for chosen return periods
T  = [2 5 10 20 50 100]';
yT = -log(-log(1 - 1./T));          % Gumbel reduced variate
QT = u + alpha * yT;

results = table(T, round(QT,1), 'VariableNames', {'ReturnPeriod_years','Q_m3s'});
disp(results)

if ~exist('results', 'dir'), mkdir('results'); end
writetable(results, 'results/return_levels.csv');

%% Step 7: Flood frequency plot
Qsorted = sort(Q);
pEmp = (1:n)' / (n+1);              % Weibull plotting position
yEmp = -log(-log(pEmp));            % observed floods on the Gumbel scale

yLine = linspace(min(yEmp), -log(-log(1 - 1/100)), 100);

figure;
plot(yEmp, Qsorted, 'o', 'MarkerFaceColor', [0.2 0.4 0.7]); hold on;
plot(yLine, u + alpha*yLine, 'r-', 'LineWidth', 1.5);
xticks(yT); xticklabels(string(T));
xlabel('Return period (years)');
ylabel('Annual maximum discharge (m^3/s)');
title('Flood frequency curve, Kauerndorf gauge (Schorgast), Gumbel fit');
legend('Observed annual maxima', 'Gumbel fit', 'Location', 'northwest');
grid on;
exportgraphics(gcf, 'figures/flood_frequency_gumbel.png', 'Resolution', 300);

%% Step 8: GEV fit (maximum likelihood)

if isempty(which('gevfit'))
    error('GEV fit needs the Statistics and Machine Learning Toolbox (not installed).');
end

parmGEV = gevfit(Q);                % returns [shape k, scale sigma, location mu]
k     = parmGEV(1);
sigma = parmGEV(2);
mu    = parmGEV(3);
fprintf('GEV parameters: shape k = %.3f, scale = %.2f, location = %.2f\n', k, sigma, mu);

% Return levels from GEV
QT_gev = gevinv(1 - 1./T, k, sigma, mu);

% Compare Gumbel, GEV and the official LfU values
Qofficial = [40 57 70 82 98 110]';  % LfU HQ2 ... HQ100, Kauerndorf
comparison = table(T, round(QT,1), round(QT_gev,1), Qofficial, ...
    'VariableNames', {'ReturnPeriod_years','Gumbel_m3s','GEV_m3s','Official_LfU_m3s'});
disp(comparison)
writetable(comparison, 'results/return_levels_comparison.csv');

%% Step 9: Plot Gumbel, GEV and official values together
pLine = exp(-exp(-yLine));          % convert the Gumbel scale back to probability

figure;
plot(yEmp, Qsorted, 'o', 'MarkerFaceColor', [0.2 0.4 0.7]); hold on;
plot(yLine, u + alpha*yLine, 'r-', 'LineWidth', 1.5);
plot(yLine, gevinv(pLine, k, sigma, mu), 'b-', 'LineWidth', 1.5);
plot(yT, Qofficial, 'ks', 'MarkerFaceColor', 'k');
xticks(yT); xticklabels(string(T));
xlabel('Return period (years)');
ylabel('Annual maximum discharge (m^3/s)');
title('Flood frequency, Kauerndorf gauge (Schorgast): Gumbel vs GEV');
legend('Observed annual maxima', 'Gumbel', 'GEV', 'Official LfU', 'Location', 'northwest');
grid on;
exportgraphics(gcf, 'figures/flood_frequency_gumbel_gev.png', 'Resolution', 300);

%% Step 10: Bootstrap confidence intervals for HQ100
rng(1);                      % fixed random seed: same result every run
nBoot = 1000;                % number of resamples
p100  = 1 - 1/100;           % non-exceedance probability of the 100-year flood

HQ100_gum = nan(nBoot, 1);
HQ100_gev = nan(nBoot, 1);

ws = warning('off', 'all');  % hide fitting warnings during the loop
for b = 1:nBoot
    % 1. Draw 46 years at random from your 46 years, with replacement
    Qb = Q(randi(n, n, 1));

    % 2. Refit Gumbel and store HQ100
    a  = sqrt(6) * std(Qb) / pi;
    ub = mean(Qb) - 0.5772 * a;
    HQ100_gum(b) = ub + a * (-log(-log(p100)));

    % 3. Refit GEV and store HQ100 (skip if the fit fails)
    try
        pb = gevfit(Qb);
        HQ100_gev(b) = gevinv(p100, pb(1), pb(2), pb(3));
    catch
    end
end
warning(ws);                 % turn warnings back on

% 95% confidence intervals: the middle 95% of the 1000 results
ci_gum = prctile(HQ100_gum, [2.5 97.5]);
ci_gev = prctile(HQ100_gev, [2.5 97.5]);

fprintf('\nHQ100 Gumbel: %.1f m3/s, 95%% interval %.1f to %.1f\n', QT(end),     ci_gum(1), ci_gum(2));
fprintf('HQ100 GEV:    %.1f m3/s, 95%% interval %.1f to %.1f\n',  QT_gev(end), ci_gev(1), ci_gev(2));
fprintf('Failed GEV fits: %d of %d\n', sum(isnan(HQ100_gev)), nBoot);

% Plot the spread of HQ100 from all resamples
figure;
edges = 50:5:300;                       % same bars for both models
histogram(HQ100_gum, edges, 'FaceAlpha', 0.6); hold on;
histogram(HQ100_gev, edges, 'FaceAlpha', 0.6);
xline(110, 'k--', 'Official LfU', 'LineWidth', 1.5);
xlim([50 300]);
xlabel('HQ100 (m^3/s)');
ylabel('Number of bootstrap samples');
title('Uncertainty of HQ100, Kauerndorf gauge (1000 bootstrap samples)');
legend('Gumbel', 'GEV', 'Location', 'northeast');
grid on;
fprintf('GEV samples above 300 m3/s (not shown): %d\n', sum(HQ100_gev > 300));
exportgraphics(gcf, 'figures/hq100_bootstrap.png', 'Resolution', 300);