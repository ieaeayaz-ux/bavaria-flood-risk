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