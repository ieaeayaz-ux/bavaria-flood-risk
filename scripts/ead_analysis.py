"""Expected annual flood damage: Kauerndorf, Untersteinach, Fölschnitz.
Damage per return period from JRC flood maps, OpenStreetMap buildings and the
Huizinga et al. (2017) depth-damage function; expected annual damage (EAD)."""
import numpy as np
import pandas as pd
import geopandas as gpd
import rasterio
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# --- Inputs
BUILDINGS = "data/raw/kauerndorf_buildings_osm.geojson"
RASTER = "data/raw/Europe_RP{}_filled_depth.tif"
RPS = [10, 20, 50, 100, 200, 500]   # return periods with a JRC map (years)
MAX_DAMAGE = 783.0    # EUR/m2, Germany, residential, structure + content, 2010 prices
PRICE_FACTOR = 1.87   # 2010 -> 2025, Destatis construction price index, residential
DEPTHS    = [0, 0.5, 1, 1.5, 2, 3, 4, 5, 6]                       # water depth (m)
FRACTIONS = [0, 0.25, 0.40, 0.50, 0.60, 0.75, 0.85, 0.95, 1.00]   # Huizinga et al. 2017, Europe
RESIDENTIAL = ["house", "apartments", "residential", "detached",
               "semidetached_house", "terrace", "farm"]

# --- 1. Buildings: area in m2 (ETRS89 / UTM 32N) and residential selection
b = gpd.read_file(BUILDINGS).to_crs(25832)
b["area"] = b.geometry.area
is_res = b["building"].isin(RESIDENTIAL) | ((b["building"] == "yes") & (b["area"] >= 40))
b = b[is_res].copy()
area = b["area"].to_numpy()
print("Residential buildings in the study box:", len(b))

# --- 2. Building centroids in the raster's coordinate system (WGS 84)
cent = b.geometry.centroid.to_crs(4326)
coords = list(zip(cent.x, cent.y))


def sample_depth(rp):
    """Flood depth (m) at each building centroid for return period rp."""
    with rasterio.open(RASTER.format(rp)) as src:
        vals = np.array([v[0] for v in src.sample(coords)], dtype=float)
        if src.nodata is not None:
            vals[vals == src.nodata] = 0.0
    vals[~np.isfinite(vals) | (vals < 0)] = 0.0
    return vals


def damage(depth, area):
    """Direct damage (EUR, 2010 prices) from water depth and footprint area."""
    frac = np.interp(depth, DEPTHS, FRACTIONS)
    return np.where(depth > 0, frac * MAX_DAMAGE * area, 0.0)


# --- 3. Damage for every return period
rows = []
for rp in RPS:
    d = sample_depth(rp)
    rows.append({"return_period": rp,
                 "annual_probability": 1 / rp,
                 "flooded_buildings": int((d > 0).sum()),
                 "damage_2010_eur": round(damage(d, area).sum())})
res = pd.DataFrame(rows)
res["damage_2025_eur"] = (res["damage_2010_eur"] * PRICE_FACTOR).round()
print(res.to_string(index=False))

hq100 = res.loc[res["return_period"] == 100, "damage_2010_eur"].item()
print(f"Check HQ100: {hq100/1e6:.2f} million EUR (QGIS: 7.37)")

# --- 4. Expected annual damage = area under damage vs. annual probability
p = res["annual_probability"].to_numpy()   # 0.1, 0.05, ..., 0.002
D = res["damage_2010_eur"].to_numpy()
middle = np.sum((p[:-1] - p[1:]) * (D[:-1] + D[1:]) / 2)  # trapezoids, HQ10 to HQ500
rare = p[-1] * D[-1]                       # rarer than HQ500: damage kept at the HQ500 value
frequent = (0.5 - p[0]) * D[0] / 2         # high variant: linear rise from HQ2 (no damage) to HQ10
ead = pd.DataFrame({
    "variant": ["low (no damage below HQ10)", "high (linear from HQ2 to HQ10)"],
    "ead_2010_eur_per_year": [round(middle + rare), round(middle + rare + frequent)],
})
ead["ead_2025_eur_per_year"] = (ead["ead_2010_eur_per_year"] * PRICE_FACTOR).round()
print(ead.to_string(index=False))

res.to_csv("results/damage_by_return_period.csv", index=False)
ead.to_csv("results/expected_annual_damage.csv", index=False)

# --- 5. Risk curve
fig, ax = plt.subplots(figsize=(7, 4.5))
ax.plot(res["return_period"], res["damage_2025_eur"] / 1e6, "o-", color="#1f4e79")
ax.set_xscale("log")
ax.set_xticks(RPS)
ax.set_xticklabels(RPS)
ax.set_ylim(bottom=0)
ax.set_ylim(bottom=0)
ax.set_xlabel("Return period (years)")
ax.set_ylabel("Direct residential damage (million EUR, 2025 prices)")
ax.set_title("Flood damage by return period, Kauerndorf area (JRC flood maps)")
ax.grid(True, which="both", alpha=0.3)
fig.tight_layout()
fig.savefig("figures/risk_curve.png", dpi=300)
print("Saved results/*.csv and figures/risk_curve.png")
