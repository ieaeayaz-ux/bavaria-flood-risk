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
