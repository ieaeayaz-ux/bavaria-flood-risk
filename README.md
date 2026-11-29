# Flood risk analysis: Schorgast at Kauerndorf (Bavaria)

A four-part flood risk study of the Schorgast in Upper Franconia, from flood statistics
to hydraulics and damage. Every step is checked against official data of the Bavarian
Environment Agency (LfU).

1. **Flood frequency analysis** (MATLAB): how large is the 100-year flood at the
   Kauerndorf gauge?
2. **Flood damage estimate** (QGIS): how much damage would a 100-year flood cause
   to residential buildings in Kauerndorf, Untersteinach and Fölschnitz?
3. **Expected annual damage** (Python): how much flood damage should the area expect
   per year, across all flood sizes?
4. **1D hydraulic model** (HEC-RAS): does a simple model of the river reproduce the
   official 100-year water level at Untersteinach?

## Key results

| Part | Result |
|---|---|
| 1 | HQ100 = 98 m³/s (Gumbel) to 128 m³/s (GEV); all official LfU return levels (HQ2 to HQ100) lie within the 95% bootstrap intervals of both fits. |
| 2 | 90 residential buildings flooded on the JRC map; 43 of them are dry on the official LfU map. Damage: €13.8 million (JRC only) vs. €6.5 million (corrected), in 2025 prices. |
| 3 | Expected annual damage €1.3 to 3.8 million per year (2025 prices), strongly overestimated because the JRC maps flood the same 90 buildings from the 10-year flood onwards. |
| 4 | The official LfU HQ100 water level lies within the modelled range (−0.41 to +0.11 m); the discharge assumption matters far more than roughness (+0.08 m for 40% higher floodplain roughness). |

**Prices:** damage is calculated in 2010 prices (Huizinga et al., 2017) and converted
to 2025 prices with the Destatis construction price index for residential buildings
(2025 = 132.6, 2010 ≈ 71, base 2021 = 100; factor 1.87). Both price levels are given
in the tables below.

## Part 1: Flood frequency analysis (MATLAB)

How large is a 100-year flood on the Schorgast at the Kauerndorf gauge?
This project estimates flood discharges for return periods of 2 to 100 years
from 46 years of observed data, and compares them with the official values.

### Data
- Daily discharge (daily mean, maximum, minimum), Kauerndorf gauge (no. 24117008),
  catchment area 247.2 km², November 1978 to 2026.
- Source: Bayerisches Landesamt für Umwelt, www.gkd.bayern.de

### Method
1. Read the daily data (MATLAB function `scripts/flood_frequency_analysis.m`, called from `scripts/run_kauerndorf.m`).
2. Assign each day to its hydrological year (1 November to 31 October).
3. Check data gaps per year and per month.
4. Keep only complete years.
5. Take the highest **daily maximum** of each year (annual maximum series).
6. Fit a Gumbel distribution (method of moments) and a GEV distribution (maximum likelihood) and calculate return levels.
7. Estimate 95% confidence intervals by bootstrap resampling (1,000 samples).
8. Plot the flood frequency curves and compare with the official LfU values.

### Data quality decisions
- Years with missing data in the flood season (November to April) were excluded:
  1954 (single value), 2024 (November, April to June missing) and 2026 (incomplete).
  2023 was kept because only September and October are missing.
- Final record: 46 hydrological years (1979 to 2025, excluding 2024).
- The daily **maximum** was used instead of the daily mean. On 28 May 2006, the
  daily mean was 50.2 m³/s but the peak was 85 m³/s: using means would have
  underestimated this flood by 40%.

![Annual maxima](figures/annual_maxima.png)

### Results

| Return period (years) | Gumbel, this study (m³/s) | Official LfU (m³/s) |
|---|---|---|
| 2   | 35.8 | 40  |
| 10  | 63.5 | 70  |
| 20  | 74.1 | 82  |
| 50  | 87.8 | 98  |
| 100 | 98.1 | 110 |

![Flood frequency curve](figures/flood_frequency_gumbel.png)

![Gumbel vs GEV](figures/flood_frequency_gumbel_gev.png)

### Validation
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

### Limitations and next steps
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

## Part 2: Flood damage estimate (QGIS)

Damage is estimated building by building from three components:

| Component | Data | Source |
|---|---|---|
| Hazard | 100-year flood water depth, ~90 m grid | JRC river flood hazard maps for Europe (Baugh et al., 2024) |
| Exposure | 2,892 building footprints around Kauerndorf and Untersteinach | © OpenStreetMap contributors (ODbL), data state 24 July 2026 |
| Vulnerability | Depth-damage function for European residential buildings; maximum damage for Germany 783 €/m² (structure 522 + content 261, 2010 prices) | Huizinga et al. (2017) |

Depth-damage function, Europe, residential buildings:

| Water depth (m) | 0 | 0.5 | 1 | 1.5 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|---|---|
| Damage fraction | 0 | 0.25 | 0.40 | 0.50 | 0.60 | 0.75 | 0.85 | 0.95 | 1.00 |

### Method
1. Reproject all data to ETRS89 / UTM zone 32N (EPSG:25832) in QGIS.
2. Assign each building the flood depth at its centroid. At 90 m resolution most
   buildings fall within a single cell; buildings at the edge of the flooded area
   are the main source of error.
3. **Validate the JRC flood map against the official LfU HQ100 maps before using it.**
4. Damage per building = damage fraction (depth) × 783 €/m² × footprint area,
   scaled from 2010 to current prices. The building-based maximum damage is used
   because building footprints are available; only the ground floor is assumed
   to be damaged.
5. Map the damage in QGIS (project file: `gis/Kauerndorf_damage.qgz`).

### Study area
The study area covers the Schorgast and the Weißer Main around their confluence at
Kauerndorf, including Untersteinach (upstream on the Schorgast) and Fölschnitz (on the
Weißer Main). The damage estimate is based on the 100-year flood map, not on the
Kauerndorf gauge alone.

### Building selection
- 130 buildings lie inside the JRC 100-year flood area.
- 90 of them are treated as residential: buildings tagged `house`, `apartments`,
  `residential`, `detached`, `semidetached_house`, `terrace` or `farm`, plus untagged
  buildings (`yes`) with a footprint of at least 40 m². Most untagged buildings in these
  villages are houses; smaller ones are mostly sheds and garages.

### Validation against the official LfU map
Each of the 90 buildings was compared with the LfU HQ100 water depth map (WMS,
Bayerisches Landesamt für Umwelt, CC BY-SA 4.0), including the separate layer for areas
behind flood defences.

| Result | Buildings |
|---|---|
| Flooded in both JRC and LfU | **47** |
| JRC flooded, LfU dry: higher ground missed by the 90 m JRC cells | 34 (30 Untersteinach, 4 Fölschnitz) |
| JRC flooded, LfU dry: behind flood defences (ignored by JRC) | 9 (Untersteinach) |
| **Total JRC flooded (residential)** | **90** |

- **Untersteinach:** the LfU map floods none of the 39 buildings that the JRC map floods.
  Along Seer Straße and Mühlenweg, houses stand on slightly higher ground between two
  river channels; the 90 m JRC cells merge the channels with this strip and give the
  houses about 3 m of water. Nine further buildings lie behind flood defences, which the
  JRC map does not account for.
- **Kauerndorf and Fölschnitz:** in the wide, low confluence area, JRC and LfU agree for
  nearly all buildings.
- **Coverage:** the JRC map does not cover the Schorgast upstream of Untersteinach
  (catchment below 150 km²), so buildings there are missing from the estimate. A missing
  hazard result does not mean no flood risk.

### Results

| Estimate | Buildings | Damage, 2010 prices | Damage, 2025 prices |
|---|---|---|---|
| JRC map only | 90 | €7.37 million | ≈ €13.8 million |
| Corrected (only buildings LfU also floods) | 47 | €3.47 million | ≈ €6.5 million |

- **The JRC map alone more than doubles the damage estimate** (factor 2.1).
- **53% of the JRC damage** comes from buildings that stay dry on the official map.
- Prices were scaled from 2010 to 2025 with the German construction price index for
  residential buildings (Destatis; 2025 = 132.6, 2010 ≈ 71, base 2021 = 100), a factor
  of about 1.87.

![Damage map: JRC vs. LfU](figures/damage_map.png)

### Limitations
- The corrected estimate still uses JRC water depths for the 47 buildings. Where LfU
  depths could be read (Fölschnitz), they were mostly 0 to 0.5 m against about 1.3 m in
  JRC, so the corrected damage is probably still too high.
- The LfU map is view-only (WMS), so buildings were classified visually.
- Only the ground floor is assumed to be damaged; one damage curve and one maximum damage
  value are used for all residential buildings; OpenStreetMap may miss buildings.
- A failure of the flood defences in Untersteinach (9 buildings) is not assessed.

### Files
- `gis/Kauerndorf_damage.qgz`: QGIS project
- `gis/residential_flooded_jrc.gpkg`: the 90 buildings with area, JRC depth (`jrc_1`),
  LfU classification (`lfu_dry`) and damage (`damaga_eur`, 2010 prices)

### Next steps
- Compare JRC and LfU water depths for the 47 flooded buildings, if LfU depth data
  become available as a dataset.

## Part 3: Expected annual damage (Python)

How much flood damage should Kauerndorf, Untersteinach and Fölschnitz expect per year,
across all flood sizes? The expected annual damage (EAD) is the loss metric used in
(re)insurance pricing.

### Method
Script: `scripts/ead_analysis.py` (Python: geopandas, rasterio, numpy, pandas, matplotlib).
1. Residential buildings: same rule as in Part 2 (1,889 in the study box).
2. Water depth at each building centroid from the JRC flood maps for the 10-, 20-, 50-,
   100-, 200- and 500-year floods.
3. Damage per building with the Huizinga et al. (2017) curve and 783 €/m² (2010 prices).
4. EAD = area under damage vs. annual probability (trapezoids between the six return
   periods). Floods rarer than 500 years keep the 500-year damage. Two variants for
   floods more frequent than 10 years: no damage (low) or a linear rise from zero at the
   2-year flood to the 10-year damage (high).

**Validation:** for the 100-year flood the script reproduces the QGIS result of Part 2
exactly (90 flooded residential buildings, €7.37 million), so both tools confirm each
other.

### Results

| Return period (years) | Flooded buildings | Damage, 2010 prices | Damage, 2025 prices |
|---|---|---|---|
| 10  | 90 | €6.66 million | €12.5 million |
| 20  | 90 | €6.96 million | €13.0 million |
| 50  | 90 | €7.21 million | €13.5 million |
| 100 | 90 | €7.37 million | €13.8 million |
| 200 | 90 | €7.50 million | €14.0 million |
| 500 | 90 | €7.65 million | €14.3 million |

| EAD variant | 2010 prices | 2025 prices |
|---|---|---|
| Low (no damage below the 10-year flood) | €0.70 million per year | €1.31 million per year |
| High (linear rise from the 2-year flood) | €2.03 million per year | €3.80 million per year |

![Risk curve](figures/risk_curve.png)

### Finding: the JRC maps are not suitable for EAD in this valley
- The JRC map floods **the same 90 buildings already in a 10-year flood**; larger floods
  only add depth, so damage rises by just 15% from the 10- to the 500-year flood.
- This is not plausible: it would mean these houses suffer about 40% damage every ten
  years on average, while the largest flood recorded at Kauerndorf since 1979 was
  roughly a 40-year event (Part 1).
- The official LfU map for frequent floods (HQhäufig, about 5 to 20 years) floods
  **no houses** in Kauerndorf and Untersteinach and at most a few in Fölschnitz.
- Because frequent floods dominate the EAD, the computed EAD is **strongly
  overestimated**. A continental 90 m flood map fills narrow valley floors already in
  frequent floods and ignores local flood defences; a reliable EAD here needs local
  hydraulic models such as the LfU maps.

### Limitations
- All limitations of Part 2 apply (JRC depths, visual LfU comparison, one damage curve).
- The tail assumptions (no or linearly rising damage below the 10-year flood, constant
  damage above the 500-year flood) are simplifications; they are small compared with
  the overestimation of frequent floods by the JRC map.

### How to run
`python3 scripts/ead_analysis.py` from the repository folder. It needs the six JRC flood
maps in `data/raw/`; see "Data and reproduction" below for the download link and file names.

## Part 4: 1D hydraulic model (HEC-RAS)

### Aim
Compute the HQ100 water level of the Schorgast at Untersteinach with a 1D steady-flow model and compare it with the official LfU HQ100 water level.

### Data
- Terrain: DGM1 (1 m digital terrain model), Bayerische Vermessungsverwaltung, geodaten.bayern.de (OpenData). Tiles merged in QGIS, EPSG:25832.
- Reference water level: LfU Bayern, HQ100 water depths (UmweltAtlas WMS), 317.75 m at the comparison point (UTM 680899, 5555926).
- Discharge: HQ100 = 110 m³/s at the Kauerndorf gauge (LfU, 1979–2021), catchment 247.2 km².

### Model setup
- Software: HEC-RAS 7.0.2, 1D steady flow, subcritical regime.
- Geometry built in RAS Mapper: river centreline of the Schorgast, 17 cross-sections (river stations 2042 to 5058), drawn perpendicular to the valley and spaced more closely at the Untere Steinach confluence.
- Bank stations set manually in each cross-section at the edges of the channel incision.
- Manning's n: channel 0.035, floodplains 0.05 (typical values after Chow, 1959).
- Downstream boundary: normal depth, slope 0.0025 (bed elevation difference of 7.53 m over 3016 m between the first and last cross-section).

### Discharge above the confluence
The Kauerndorf HQ100 includes the Untere Steinach. The Schorgast catchment above the confluence was estimated as 247.2 − 139.45 = 107.75 km² (slightly overestimated, since it includes the area between the confluence and the gauge). Three scenarios were run, with 110 m³/s below the confluence (from cross-section 3505) in all of them:
- Split48: linear area ratio, 107.75 / 247.2 × 110 = 48 m³/s
- Power62: area ratio with exponent 0.7, giving about 62 m³/s (flood peaks scale less than linearly with catchment area)
- Full110: 110 m³/s, conservative upper bound

### Results (cross-section 4032, LfU HQ100 = 317.75 m)
| Run | Flow above confluence | Floodplain n | Water level | Difference to LfU |
|---|---|---|---|---|
| Split48 | 48 m³/s | 0.05 | 317.34 m | −0.41 m |
| Power62 | 62 m³/s | 0.05 | 317.49 m | −0.26 m |
| Power62 | 62 m³/s | 0.07 | 317.57 m | −0.18 m |
| Full110 | 110 m³/s | 0.05 | 317.86 m | +0.11 m |

### Findings
- The LfU water level lies between the scenarios. The flow assumption above the confluence has the largest effect (0.52 m between 48 and 110 m³/s).
- Increasing the floodplain roughness by 40% raises the water level by only 0.08 m at this section.
- Doubling the flow raises the water level by about half a metre, because the wide, flat valley floor spreads additional water sideways. In this valley the flooded area grows faster than the flood depth.
- Matching the LfU value through the discharge alone would require about 95 m³/s from the Schorgast, which is implausible given the catchment sizes. The remaining difference more likely comes from model simplifications.

### Limitations
- Bridges in Untersteinach are not yet included; they would raise upstream water levels.
- The river centreline cuts across meanders, so channel lengths are underestimated and the bed slope slightly overestimated.
- DGM1 is laser-scanned and does not capture the channel bed below the water surface, so the channel cross-section is underestimated.
- Steady 1D flow with normal-depth boundary; the model is compared at one point only.

### Files
`hecras_small/` (HEC-RAS 7.0.2, SI units):
- `Schorgas.prj`: project file.
- `Schorgas.g01`: geometry, floodplain n = 0.05; `Schorgas.g02`: geometry with floodplain n = 0.07 (sensitivity run).
- `Schorgas.f01`: steady flow file with the three discharge scenarios (Split48, Power62, Full110).
- `Schorgas.p01`, `Schorgas.p02`: plans for the two geometries.
- `Schorgas.rasmap`: RAS Mapper settings; `ETRS89_UTM32N.prj`: projection (EPSG:25832).

The terrain (DGM1) and the large result files (`.hdf`) are not included because of their size; the terrain can be downloaded from geodaten.bayern.de.

## Data and reproduction

**Included in this repository**
- `data/raw/kauerndorf_daily.csv`: daily discharge, Kauerndorf gauge (GKD Bayern).
- `data/raw/kauerndorf_buildings_osm.geojson`: building footprints (© OpenStreetMap contributors, ODbL).
- `data/raw/jrc_depth_damage_functions.xlsx`: JRC depth-damage functions (Huizinga et al., 2017).
- `gis/`: QGIS project and the GeoPackage with the 90 flooded buildings.
- `hecras_small/`: HEC-RAS project, geometry, flow and plan files (Part 4).

**Not included (too large), download before running**
- JRC flood hazard maps for Europe, six return periods, from
  https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/CEMS-EFAS/flood_hazard/
  Save these files in `data/raw/`:
  `Europe_RP10_filled_depth.tif`, `Europe_RP20_filled_depth.tif`,
  `Europe_RP50_filled_depth.tif`, `Europe_RP100_filled_depth.tif`,
  `Europe_RP200_filled_depth.tif`, `Europe_RP500_filled_depth.tif`.
- DGM1 terrain (1 m) for Part 4, from https://geodaten.bayern.de/opengeodata/
  (Digitales Geländemodell 1 m, 1 km tiles around Untersteinach, EPSG:25832).

## How to run

**Part 1 (MATLAB, Statistics and Machine Learning Toolbox):** open MATLAB in the
repository folder and run `scripts/run_kauerndorf.m`.

The analysis is a reusable function and works for any daily discharge file
(Tageswerte) from www.gkd.bayern.de:

```matlab
res = flood_frequency_analysis('data/raw/<gauge>.csv', 'StartYear', 1980);
disp(res.returnLevels)
```

Hydrological years are used only if at least 90% of the flood season
(November to April) has data (option `MinFloodSeasonCoverage`).

**Part 2 (QGIS):** open `gis/Kauerndorf_damage.qgz`.

**Part 3 (Python 3 with geopandas, rasterio, numpy, pandas, matplotlib):** download the
six JRC maps (see above), then run `python3 scripts/ead_analysis.py`.

**Part 4 (HEC-RAS 7.0.2, Windows):** download the DGM1 tiles, merge them in QGIS, open
the project in `hecras_small/`, create the terrain in RAS Mapper and run the steady flow plan.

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
- Baugh, C. et al. (2024). River flood hazard maps for Europe. European Commission,
  Joint Research Centre (JRC), CEMS-EFAS flood hazard dataset.
- Chow, V. T. (1959). *Open-Channel Hydraulics*. McGraw-Hill.
