# Vegetation heterogeneity from drone and satellite (HVH, SVH) and pollinators on Lesvos

## 1. Research question

- Does vegetation heterogeneity measured by drone, in height (Height Variation Hypothesis, HVH; [Torresani et al. 2020](https://doi.org/10.1016/j.ecolind.2020.106520)) and in colour (Spectral Variation Hypothesis, SVH; [Rocchini et al. 2004](https://doi.org/10.1016/j.actao.2004.03.008)), explain pollinator abundance (and, if the data allow, richness)?
- Second level, depending on time: at which resolution is the relationship lost when moving from drone to satellite (Sentinel-2)?

HVH and SVH are two measures of the same heterogeneity, not competing hypotheses.

## 2. Study design

- 5 plots of 600 x 600 m ([Papadopoulou et al. 2026](https://doi.org/10.5194/ica-abs-12-109-2026)), ANTENNA 2025 project.
- 4 sampling rounds per plot; in each round, on the same day: drone flight, transect walk across the plot, pan trap collection.
- Unit of analysis: plot x round, n = 20 (4 repeated observations on each of 5 plots).
- Main analysis: transects at plot level. Secondary, exploratory analysis: pan traps, starting from a table of counts and zeros by round, plot and trap. The two methods may catch different bees: this is a difference to describe. The sampling effort is not clear yet.

## 3. Data

### 3.1 Pollinators

- Transects (main): more than 200 individuals identified to genus and, where possible, to species (identifications not final).
- Pan traps (secondary): 9 traps per plot (3 coloured bowls = 1 trap), around 100 individuals.
- Survey effort still to be obtained completely, but the picture is clear.

### 3.2 Drone

- RGB flights at 100 m over the whole plot (about 3 cm), calibrated for light; point clouds and DSM produced by the lab, no DTM: it has to be derived from the point clouds (see 4.1).
- Flights at 25 m over the pan traps (about 0.7 cm) are present as well, possibly only for the secondary analysis.
-

### 3.3 Satellite (second level)   IFFF......

- Sentinel-2 L2A (10 m), scene closest to each round.
- Meta 1 m canopy height map updated with dNBR in engine, very interesting, but it may not work out

## 4. Processing of drone data

### 4.1 Canopy height model (scripts 01 to 04)

Method of Torresani et al. 2024 https://doi.org/10.1038/s41598-023-50308-9 in R.

1. **DTM**, one per plot: lowest points every 50 cm, then `rasterize_canopy` with the `dsmtin` algorithm, at 10, 25 and 50 cm (script 01). It is made once, from the flight whose orthomosaic shows the most bare soil (how to measure this is still open: for now there is only one orthomosaic, of one plot and one date, and from Sentinel data it is possible to get an idea), and used for all four rounds, so that the differences in the CHM between rounds come from the vegetation and not from the DTM.
2. **Check of the DTM** against a LiDAR DTM, available for one plot only: random points (10 per area), linear regression drone ~ LiDAR, R2 and p-value, at 50 cm (script 02). In addition: mean difference and RMSE in meters.
3. **DSM and CHM**: DSM with `dsmtin` from all the points, CHM = DSM of each flight - DTM of its plot, at 10, 25 and 50 cm; one resolution will be chosen as the main one (script 03). Negative CHM values are counted, not set to zero.
4. **Check of the CHM** against a LiDAR CHM on vegetation patches visible in both models: one random point per patch, same regression (script 04).

The LiDAR is only a check: it does not enter in the DTM. DSM and DTM must have the same vertical reference. The lowest-point filter can follow the canopy of shrubs wider than the 50 cm cell (seen in the synthetic tests); how the DTM represents large rocks has to be checked before heights are interpreted, because even in the tests this was a problem.

### 4.2 Green index

A green index computed from the RGB orthomosaic of each round (index to be chosen from the literature).

### 4.3 Heterogeneity metrics, whole mosaic

Calculated on the whole plot mosaic, including bare ground, rocks and fallen trunks (nesting resources).

- **Main metric:** Rao's Q ([Rocchini et al. 2017](https://doi.org/10.1016/j.ecolind.2016.07.039); properties in [Rocchini et al. 2024](https://doi.org/10.1007/s12080-024-00587-3)):
  - on CHM heights, with absolute distance |hi - hj|;
  - on a green index.
- **Comparison metrics**, as in Torresani et al. 2024:
  - coefficient of variation, on heights and on the green index;
  - Simpson and Berger-Parker, on classes fixed for all plots and rounds, with two class widths (widths?)
  - multivariate Rao's Q on the three RGB bands.
- IF and when the soil/rock/vegetation mask is available: whole mosaic compared with vegetation only, first on one or two rounds. But, most probably, something similar needs to be built before, see 

## 5. Analysis

### 5.1 First table: one row per plot and round

| Column | Content | Source |
| --- | --- | --- |
| plot, round, date | plot code (1-5), sampling round (1-4), day of flight, transect and pan traps | ANTENNA |
| flight_id | matching drone flight | lab |
| transect_n | individuals counted on the transect | ANTENNA |
| transect_length, transect_minutes, start_time | survey effort | ANTENNA |
| temperature, wind, cloud | survey conditions | ANTENNA |
| pantrap_n, pantrap_zeros | pan trap counts, traps with zero catches | ANTENNA |
| rao_height, rao_green | main metrics, added after the processing | section 4 |

### 5.2 Checks before any model

1. Is the transect effort comparable across plots and rounds?
2. Pan traps: table of counts and zeros by round, plot and trap, to see how much information there is.
3. Richness only if counts and the consistency of identifications allow it.

### 5.3 Exploratory plot

For each plot, the four observations in date order (heterogeneity and counts(transects?)): to see whether the association comes from differences among plots, from changes within a plot over time, or from a seasonal pattern shared by all plots.

### 5.4 Test, only if there is enough variation

- Response: transect counts (Will be Poisson or negative binomial),
- Predictors: one heterogeneity metric at a time, with plot and sampling round as fixed effects. (20-4-5=11 gnicca cmq)
- With one index there are 9 parameters (10 with the negative binomial) on 20 rows; the effect between plots stays descriptive.
- Metrics are compared descriptively, not to select a winner.
- If richness is possible: the two-model scheme of [Lázaro et al. 2016](https://doi.org/10.1111/een.12310)

### 5.5 Second level: Sentinel-2

The same plot-level table is the basis for a later comparison with Sentinel-2 and the Meta map, depending on how many usable pixels fall in each plot (a 600 m plot is 3,600 pixels at 10 m). Proposed conditions: the drone analysis is complete, cloud-free images fall close to the four dates, enough pixels per plot, a Meta map version and the fire history of the plots are available.

## 6. Open points

- Main CHM resolution (10, 25 or 50 cm).
- Choice of the green index.
- DTM under shrubs and next to large rocks: the vegetation is different from the grasslands of Torresani et al. 2024, so the 50 cm ground-point selection is tested on one plot before applying it to all five.
- one joint Rao's Q on heights and green index would be cool.

Notes:

- the script for the synthetic scenes (a wavy terrain with dome-shaped shrubs, 150 points per m2) and the test were entirely run and done by Claude (Opus 5.5). They test the code, not how it will go on Lesvos. On the synthetic scene the DTM in chunks gives the same lowest points as the whole cloud, the DTM on bare ground is about 2.5 cm below the true terrain, and under shrubs 2 m wide and 1 m high it rises on average by 0.37 m (problem).
- Method: Torresani M., Rocchini D., Ceola G. et al. (2024). Grassland vertical height heterogeneity predicts flower and bee diversity: an UAV photogrammetric approach
