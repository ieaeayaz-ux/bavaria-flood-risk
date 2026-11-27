function out = flood_frequency_analysis(file, varargin)
%FLOOD_FREQUENCY_ANALYSIS Annual-maximum flood frequency analysis for a GKD Bayern gauge.
%
%   out = flood_frequency_analysis(file) reads a daily discharge CSV exported
%   from www.gkd.bayern.de (Tageswerte), selects complete hydrological years,
%   builds the annual maximum series, fits Gumbel (method of moments) and GEV
%   (maximum likelihood), and estimates bootstrap 95% confidence intervals.
%
%   Options (name-value pairs):
%     'StartYear'              first hydrological year to use (default: all)
%     'EndYear'                last hydrological year to use (default: all)
%     'MinFloodSeasonCoverage' minimum share of Nov-Apr days with data (default 0.9)
%     'ReturnPeriods'          return periods in years (default [2 5 10 20 50 100])
%     'NBoot'                  number of bootstrap samples (default 1000)
%     'Seed'                   random seed for reproducibility (default 1)
%
%   Requires the Statistics and Machine Learning Toolbox.

%% Options
p = inputParser;
addRequired(p, 'file', @(x) ischar(x) || isstring(x));
addParameter(p, 'StartYear', -Inf, @isnumeric);
addParameter(p, 'EndYear', Inf, @isnumeric);
addParameter(p, 'MinFloodSeasonCoverage', 0.9, @(x) x > 0 && x <= 1);
addParameter(p, 'ReturnPeriods', [2 5 10 20 50 100], @isnumeric);
addParameter(p, 'NBoot', 1000, @isnumeric);
addParameter(p, 'Seed', 1, @isnumeric);
parse(p, file, varargin{:});
o = p.Results;

if isempty(which('gevfit'))
    error('This function needs the Statistics and Machine Learning Toolbox.');
end

%% 1. Read the GKD file
opts = delimitedTextImportOptions('NumVariables', 5);
opts.Delimiter     = ';';
opts.DataLines     = [12 Inf];
opts.VariableNames = {'Datum','Mittelwert','Maximum','Minimum','Status'};
opts.VariableTypes = {'datetime','double','double','double','string'};
opts = setvaropts(opts, {'Mittelwert','Maximum','Minimum'}, 'DecimalSeparator', ',');
opts = setvaropts(opts, 'Datum', 'InputFormat', 'yyyy-MM-dd');
data = readtable(file, opts);
data = data(~isnat(data.Datum), :);

%% 2. Hydrological year (1 November to 31 October)
data.HydroYear = year(data.Datum) + (month(data.Datum) >= 11);

%% 3. Data coverage in the flood season (November to April)
years    = unique(data.HydroYear);
inSeason = month(data.Datum) >= 11 | month(data.Datum) <= 4;
valid    = ~isnan(data.Maximum);
coverage = zeros(size(years));
for i = 1:numel(years)
    y = years(i);
    expected    = days(datetime(y, 5, 1) - datetime(y-1, 11, 1));
    coverage(i) = sum(data.HydroYear == y & inSeason & valid) / expected;
end
used = coverage >= o.MinFloodSeasonCoverage & years >= o.StartYear & years <= o.EndYear;
yearInfo = table(years, round(coverage, 3), used, ...
    'VariableNames', {'HydroYear','FloodSeasonCoverage','Used'});
data = data(ismember(data.HydroYear, years(used)) & valid, :);

%% 4. Annual maximum series, with the date of each peak
hy = unique(data.HydroYear);
Qmax    = zeros(numel(hy), 1);
dateMax = NaT(numel(hy), 1);
for j = 1:numel(hy)
    sub = data(data.HydroYear == hy(j), :);
    [Qmax(j), k] = max(sub.Maximum);
    dateMax(j)   = sub.Datum(k);
end
annualMax = table(hy, dateMax, Qmax, 'VariableNames', {'HydroYear','Date','Qmax'});

%% 5. Gumbel fit (method of moments)
Q  = annualMax.Qmax;
n  = numel(Q);
T  = o.ReturnPeriods(:);
pT = 1 - 1 ./ T;
yT = -log(-log(pT));
alpha  = sqrt(6) * std(Q) / pi;
u      = mean(Q) - 0.5772 * alpha;
QT_gum = u + alpha * yT;

%% 6. GEV fit (maximum likelihood)
parm   = gevfit(Q);                    % [shape k, scale sigma, location mu]
QT_gev = gevinv(pT, parm(1), parm(2), parm(3));

%% 7. Bootstrap 95% confidence intervals
oldRng = rng;  rng(o.Seed);
bootGum = nan(o.NBoot, numel(T));
bootGev = nan(o.NBoot, numel(T));
ws = warning('off', 'all');
for b = 1:o.NBoot
    Qb = Q(randi(n, n, 1));
    a  = sqrt(6) * std(Qb) / pi;
    ub = mean(Qb) - 0.5772 * a;
    bootGum(b, :) = (ub + a * yT)';
    try
        pb = gevfit(Qb);
        bootGev(b, :) = gevinv(pT, pb(1), pb(2), pb(3))';
    catch
    end
end
warning(ws);  rng(oldRng);
ciGum = prctile(bootGum, [2.5 97.5], 1);
ciGev = prctile(bootGev, [2.5 97.5], 1);

returnLevels = table(T, round(QT_gum,1), round(ciGum(1,:)',1), round(ciGum(2,:)',1), ...
                        round(QT_gev,1), round(ciGev(1,:)',1), round(ciGev(2,:)',1), ...
    'VariableNames', {'T_years','Gumbel','Gumbel_CI_low','Gumbel_CI_high', ...
                      'GEV','GEV_CI_low','GEV_CI_high'});

%% Output
out.file         = file;
out.yearInfo     = yearInfo;
out.annualMax    = annualMax;
out.gumbel       = struct('u', u, 'alpha', alpha);
out.gev          = struct('k', parm(1), 'sigma', parm(2), 'mu', parm(3));
out.returnLevels = returnLevels;
out.bootstrap    = struct('Gumbel', bootGum, 'GEV', bootGev);
end