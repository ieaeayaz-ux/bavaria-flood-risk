# Flood frequency analysis: Schorgast at Kauerndorf (Bavaria)

How large is a 100-year flood on the Schorgast at the Kauerndorf gauge?
This project estimates flood discharges for return periods of 2 to 100 years
from 46 years of observed data, and compares them with the official values.

## Data
- Daily discharge (daily mean, maximum, minimum), Kauerndorf gauge (no. 24117008),
  catchment area 247.2 km², November 1978 to 2026.
- Source: Bayerisches Landesamt für Umwelt, www.gkd.bayern.de

## Method
1. Read the daily data (MATLAB, `scripts/flood_frequency.m`).
2. Assign each day to its hydrological year (1 November to 31 October).
3. Check data gaps per year and per month.
4. Keep only complete years.
5. Take the highest **daily maximum** of each year (annual maximum series).
6. Fit a Gumbel distribution (method of moments) and calculate return levels.
7. Plot the flood frequency curve and compare with official LfU values.

## Data quality decisions
- Years with missing data in the flood season (November to April) were excluded:
  1954 (single value), 2024 (November, April to June missing) and 2026 (incomplete).
  2023 was kept because only September and October are missing.
- Final record: 46 hydrological years (1979 to 2025, excluding 2024).
- The daily **maximum** was used instead of the daily mean. On 28 May 2006, the
  daily mean was 50.2 m³/s but the peak was 85 m³/s: using means would have
  underestimated this flood by 40%.

![Annual maxima](figures/annual_maxima.png)

## Results

| Return period (years) | Gumbel, this study (m³/s) | Official LfU (m³/s) |
|---|---|---|
| 2   | 35.8 | 40  |
| 10  | 63.5 | 70  |
| 20  | 74.1 | 82  |
| 50  | 87.8 | 98  |
| 100 | 98.1 | 110 |

![Flood frequency curve](figures/flood_frequency_gumbel.png)

![Gumbel vs GEV](figures/flood_frequency_gumbel_gev.png)

## Validation
- The five largest floods in the processed data match the official LfU record
  exactly (largest: 85 m³/s on 28 May 2006), which confirms the data processing.
- Restricting the record to 1979 to 2021 (the LfU reference period) changed HQ100
  by only 1.4 m³/s (98.1 to 99.5 m³/s). The remaining gap of about 10% to the
  official HQ100 is therefore mainly due to the choice of distribution: the Gumbel
  fit underestimates the 5 to 20-year floods.
- A GEV fit (maximum likelihood, shape k = 0.22) matches the official values up to the 20-year flood (80.9 vs 82 m³/s) but overshoots at longer return periods (HQ100 = 127.9 vs 110 m³/s). 
- Gumbel underestimates (98.1 m³/s). Depending on the distribution, HQ100 ranges from 98 to 128 m³/s. With only 46 years of data, the estimate for the 100-year flood is an extrapolation and depends strongly on the distribution choice and the shape parameter.
- - All official LfU return levels (HQ2 to HQ100) lie within the bootstrap 95%
  confidence intervals of both the Gumbel and the GEV fit.

## Limitations and next steps
- Gumbel has a fixed shape and cannot follow the curvature of the observed floods.
  Next step: fit a GEV distribution and compare.
- No floods above 60 m³/s occurred after 2012. The method assumes flood behaviour
  does not change over time (stationarity), which may not hold under climate change.
- Recent data (2023 onwards) is raw data that has not yet been checked by the agency.
- The estimate of HQ100 depends strongly on the distribution (98 to 128 m³/s).
  Next step: quantify this uncertainty with a bootstrap confidence interval.
-  Bootstrap 95% confidence intervals (1000 resamples) for HQ100: Gumbel 81 to 112 m³/s,
 -  GEV 87 to 265 m³/s. The official value (110 m³/s) lies inside both. The GEV interval
 -  is much wider because its shape parameter is poorly constrained by 46 years of data;
 - the narrow Gumbel interval reflects its fixed shape, not higher reliability.

![HQ100 bootstrap](figures/hq100_bootstrap.png)

## Literature
- Coles, S. (2001). *An Introduction to Statistical Modeling of Extreme Values*.
  Springer, London. (GEV distribution, maximum likelihood)
- Merz, B., Kreibich, H., Schwarze, R., Thieken, A. (2010). Review article
  "Assessment of economic flood damage". *Natural Hazards and Earth System Sciences*,
  10, 1697-1724. https://doi.org/10.5194/nhess-10-1697-2010
- Huizinga, J., de Moel, H., Szewczyk, W. (2017). *Global flood depth-damage
  functions: Methodology and the database with guidelines*. JRC Technical Report
  EUR 28552 EN. https://doi.org/10.2760/16510
- Dottori, F. et al. (2022). A new dataset of river flood hazard maps for Europe and
  the Mediterranean Basin. *Earth System Science Data*, 14, 1549-1569.

## How to run
Open MATLAB in the repository folder and run `scripts/run_kauerndorf.m`
(requires the Statistics and Machine Learning Toolbox).

The analysis is a reusable function and works for any daily discharge file
(Tageswerte) from www.gkd.bayern.de:

```matlab
res = flood_frequency_analysis('data/raw/<gauge>.csv', 'StartYear', 1980);
disp(res.returnLevels)
```

Hydrological years are used only if at least 90% of the flood season
(November to April) has data (option `MinFloodSeasonCoverage`).
