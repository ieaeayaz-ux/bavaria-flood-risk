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

keep = (data.HydroYear >= 1979) & (data.HydroYear <= 2025) & (data.HydroYear ~= 2024);
data = data(keep, :);

numel(unique(data.HydroYear))

[~, i] = max(data.Maximum);
data(i, :)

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