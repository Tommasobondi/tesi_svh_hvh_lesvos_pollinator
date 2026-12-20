# Vegetation heterogeneity from drone and satellite (HVH, SVH) and pollinators on Lesvos

# 1. Research question

- Does vegetation heterogeneity measured by drone, in height (Height Variation Hypothesis, HVH; [Torresani et al. 2020](https://doi.org/10.1016/j.ecolind.2020.106520)) and in colour (Spectral Variation Hypothesis, SVH; [Rocchini et al. 2004](https://doi.org/10.1016/j.actao.2004.03.008)), explain pollinator abundance (and, if the data allow, richness)?
- Second level, depending on time: at which resolution is the relationship lost when moving from drone to satellite (Sentinel-2)?

HVH and SVH are two measures of the same heterogeneity, not competing hypotheses.

## 2. Study design

- 5 plots of 600 x 600 m ([Papadopoulou et al. 2026](https://doi.org/10.5194/ica-abs-12-109-2026)), ANTENNA 2025 project.
- 4 sampling rounds per plot; in each round, on the same day: drone flight, transect walk across the plot, pan trap collection.
- Unit of analysis: plot x round, n = 20 (4 repeated observations on each of 5 plots).
- Main analysis: tall insect at plot level. Secondary, exploratory analysis: pan traps, starting from a table of counts and zeros by round, plot and trap. The two methods may catch different bees: this is a difference to describe. Effort are not clear yet.

## 3. Data

### 3.1 Pollinators

- Transects (main):  more tha 200 individuals identified to genus and, where possible, to species (identifications not final).
- Pan traps (secondary): 9 traps per plot (3 coloured bowls = 1 trap), around 100 individuals.
- Survey effort still to be obtained completly, but immage is clear

### 3.2 Drone

- RGB flights at 100 m over the whole plot (about 3 cm), calibrated for light; point clouds and DSM produced by the lab, noo DTM: have to be derived derived from the point clouds (see 4.1).
- Flights at 25 m over the pan traps (about 0.7 cm) are present as well, eventually only for the secondary analysis.
-

### 3.3 Satellite (second level)   IFFF......

- Sentinel-2 L2A (10 m), scene closest to each round.
- Meta 1 m canopy height map updated with dNBR in engine, very intresting, but set to fail

## 4. Processing of drone data

### 4.1 Canopy height model (scripts 01 to 04)

Method of Torresani et al. 2024 https://doi.org/10.1038/s41598-023-50308-9 in r.

1. **DTM**, one per plot: lowest points every 50 cm, then `rasterize_canopy` with the `dsmtin` algorithm, at 10, 25 and 50 cm (script 01). It is made once, from the flight whose orthomosaic shows the most bare soil (how to measure this is still open; for now no flight anyway, from sentinel data is possible to have an idea, and used for all four rounds, so that the differences in the CHM between rounds come from the vegetation and not from the DTM.
2. **Check of the DTM** against a LiDAR DTM, if one is available: random points (10 per area), linear regression drone ~ LiDAR, R2 and p-value, at 50 cm (script 02). In addition: mean difference and RMSE in meters.
3. **DSM and CHM**: DSM with `dsmtin` from all the points, CHM = DSM of each flight - DTM of its plot, at 10, 25 and 50 cm; one resolution will be chosen as the main one (script 03). Negative CHM values are counted, not set to zero.
4. **Check of the CHM** against a LiDAR CHM on vegetation patches visible in both models: one random point per patch, same regression (script 04).

The LiDAR is only a check: it does not enter in the DTM. DSM and DTM must have the same vertical reference. The lowest-point filter can follow the canopy of shrubs wider than the 50 cm cell (seen in the synthetic tests); how the DTM represents large rocks has to be checked before heights are interpreted because even in test this bring a problem

### 4.2 Green index

A green index computed from the RGB orthomosaic of each round (index to be chosen from the literature).

### 4.3 Heterogeneity metrics, whole mosaic

Calculated on the whole plot mosaic, including bare ground, rocks and fallen trunks (nesting resources).

- **Main metric:** Rao's Q Rocchini et al. 2017](https://doi.org/10.1016/j.ecolind.2016.07.039) properties in [Rocchini et al. 2024](https://doi.org/10.1007/s12080-024-00587-3)):
  - on CHM heights, with absolute distance |hi - hj|;
  - on a green index and multiband to test.
- **Comparison metrics**, as in Torresani et al. 2024:
  - coefficient of variation, on heights and on the green index;
  - Simpson and Berger-Parker, on classes fixed for all plots and rounds, with two class widths (widths?)
  - multivariate Rao's Q on the three RGB bands.
- IF and when hen the soil/rock/vegetation mask is available: whole mosaic compared with vegetation only, first on one or two rounds. But, most probaly something similar need to be build before, see 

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
- If richness is possible: the two-model scheme of Lazaro et al. 2016

### 5.5 Second level: Sentinel-2

The same plot-level table is the basis for a later comparison with Sentinel-2 and the Meta map, depending on how many usable pixels fall in each plot (a 600 m plot is 3,600 pixels at 10 m). Proposed conditions: the drone analysis is complete, cloud-free images fall close to the four dates, enough pixels per plot, a Meta map version and the fire history of the plots are available.

## 6. Open points

- Main CHM resolution (10, 25 or 50 cm).
- Choice of the green index.
- DTM under shrubs and next to large rocks apparently, a mediterranean method is needed.
- one joint Rao's Q on heights and green index would be cool.

## Where the code is

All the scripts are in [`script/`](script/). They are numbered in the order, the tests on synthetic data written by Claude,
Script 
| [`dtm/01_funzioni_dtm.R`](script/dtm/01_funzioni_dtm.R) | Functions for the DTM: list of flights, plot of a flight, returns of the cloud, opening in chunks with the spatial index, (not working in 16 gb pc, claude made chunk size from the memory, pazzesco) lowest points, DTM of a chunk, saving, table of checks | | |
| [`dtm/01_dtm_da_nuvole.R`](script/dtm/01_dtm_da_nuvole.R) | DTM of every plot at 10, 25 and 50 cm, from the flight written in `volo_dtm` (lowest points every 50 cm, then `dsmtin`) | point clouds in `dati/drone/nuvole` | `dati/drone/dtm`: lowest points, DTM, `controlli_dtm.csv` |
| [`claude_check/01_prova_simulata.R`](script/claude_check/01_prova_simulata.R) | Test of script 01 on a synthetic cloud with known terrain: chunks against one block, DTM against the true terrain | none (synthetic) | temporary folder |
| [`dtm/02_funzioni_controllo.R`](script/dtm/02_funzioni_controllo.R) | Functions for the checks: values under points, random points, regression with R2, p-value, mean difference and RMSE, plot with the 1:1 line | | |
| [`dtm/02_controllo_dtm_lidar.R`](script/dtm/02_controllo_dtm_lidar.R) | Check of the drone DTM against the LiDAR DTM of a plot | LiDAR DTM in `dati/drone/lidar`, drone DTM at 50 cm | `dati/drone/controlli`: points, statistics, figure |
| [`chm/03_funzioni_chm.R`](script/chm/03_funzioni_chm.R) | Functions for the DSM and the CHM (DSM = `dsmtin` on all the points, CHM = DSM - DTM, points per pixel as a check) | | |
| [`chm/03_chm_da_nuvole.R`](script/chm/03_chm_da_nuvole.R) | DSM and CHM of every flight at 10, 25 and 50 cm; every flight subtracts the DTM of its plot | point clouds, DTM from script 01 | `dati/drone/dsm`, `risultati/chm`: DSM, CHM, density, `controlli_chm.csv` |
| [`chm/04_controllo_chm_lidar.R`](script/chm/04_controllo_chm_lidar.R) | Check of the drone CHM against the LiDAR CHM on shrub polygons | LiDAR DSM and DTM, shrub polygons, drone CHM at 50 cm | `dati/drone/controlli`: points, statistics, figure |
| [`claude_check/prova_simulata_02_04_CLAUDE.R`](script/claude_check/prova_simulata_02_04_CLAUDE.R) | The four steps in a row on a synthetic scene, with a fake LiDAR that knows the true terrain and surface | none (synthetic) | temporary folder ||

Notes:

- the script for the the synthetic scenes (a wavy terrain with dome-shaped shrubs, 150 points per m2) and the test were entirely run and done by Claude (Opus 5.5). They test the code, not how it will go on Lesvos. On the synthetic scene the DTM in chunks gives the same lowest points as the whole cloud, the DTM on bare ground is about 2.5 cm below the true terrain, and under shrubs 2 m wide and 1 m high it rises on average by 0.37 m (problem).
- Method: Torresani M., Rocchini D., Ceola G. et al. (2024). Grassland vertical height heterogeneity predicts flower and bee diversity: an UAV photogrammetric approach
