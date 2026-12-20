# Vegetation heterogeneity from drone and satellite (HVH, SVH) and pollinators on Lesvos

script tested on sintethic data made by claude

## 1. Research question

- Does vegetation heterogeneity measured by drone, in height (Height Variation Hypothesis, HVH; [Torresani et al. 2020](https://doi.org/10.1016/j.ecolind.2020.106520)) and in colour (Spectral Variation Hypothesis, SVH; [Rocchini et al. 2004](https://doi.org/10.1016/j.actao.2004.03.008)), explain pollinator abundance (and, if the data allow, richness)?
- Second level, depending on time: at which resolution is the relationship lost when moving from drone to satellite (Sentinel-2)?

HVH and SVH are two measures of the same heterogeneity, not competing hypotheses.

## 2. Study design

- 5 plots of 600 x 600 m ([Papadopoulou et al. 2026](https://doi.org/10.5194/ica-abs-12-109-2026)), ANTENNA 2025 project.
- 4 sampling rounds per plot; in each round, on the same day: drone flight, transect walk across the plot, pan trap collection.
- Unit of analysis: plot x round, n = 20 (4 repeated observations on each of 5 plots).
- Main analysis: transects at plot level. Secondary, exploratory analysis: pan traps, starting from a table of counts and zeros by round, plot and trap. The two methods may catch different bees: this is a difference to describe.
- Design approved by D. Rocchini on 14 December 2026. With 5 plots all results are exploratory.

## 3. Data

### 3.1 Pollinators

- Transects (main): 248 individuals, bees only, identified to genus and, where possible, to species (identifications not final).
- Pan traps (secondary): 9 traps per plot (3 coloured bowls = 1 trap), 99 individuals.
- Survey effort still to be obtained from ANTENNA: transect length, duration, start time, weather; exposure time of the pan traps.

### 3.2 Drone

- RGB flights at 100 m over the whole plot (about 3 cm), calibrated for light; point clouds and DSM produced by the lab.
- There is no DTM: it is derived from the point clouds (see 4.1).
- Flights at 25 m over the pan traps (about 0.7 cm): only for the secondary analysis.
- Still to obtain: point density, errors and vertical reference of the clouds (the test flight is RTK with ellipsoidal heights); a soil/rock/vegetation mask.

### 3.3 Satellite (second level)   IFFF......

- Sentinel-2 L2A (10 m), scene closest to each round.
- Meta 1 m canopy height map ([Tolan et al. 2024](https://doi.org/10.1016/j.rse.2023.113888)), updated with dNBR.

## 4. Processing of drone data

### 4.1 Canopy height model (scripts 01 to 04)

Method of [Torresani et al. 2024](https://doi.org/10.1038/s41598-023-50308-9) (pp. 4-6), with lidR in R.

1. **DTM**, one per plot: lowest points every 50 cm, then `rasterize_canopy` with the `dsmtin` algorithm, at 10, 25 and 50 cm (script 01). It is made once, from the flight whose orthomosaic shows the most bare soil (how to measure this is still open; for now the flight is chosen by eye), and used for all four rounds, so that the differences in the CHM between rounds come from the vegetation and not from the DTM.
2. **Check of the DTM** against a LiDAR DTM, if one is available: random points (10 per area), linear regression drone ~ LiDAR, R2 and p-value, at 50 cm (script 02). In addition: mean difference and RMSE in meters.
3. **DSM and CHM**: DSM with `dsmtin` from all the points, CHM = DSM of each flight - DTM of its plot, at 10, 25 and 50 cm; one resolution will be chosen as the main one (script 03). Negative CHM values are counted, not set to zero.
4. **Check of the CHM** against a LiDAR CHM on vegetation patches visible in both models: one random point per patch, same regression (script 04).

The LiDAR is only a check: it does not enter in the DTM. DSM and DTM must have the same vertical reference. The lowest-point filter can follow the canopy of shrubs wider than the 50 cm cell (seen in the synthetic tests); how the DTM represents large rocks has to be checked before heights are interpreted.

### 4.2 Green index

A green index computed from the RGB orthomosaic of each round (index to be chosen from the literature).

### 4.3 Heterogeneity metrics, whole mosaic

Calculated on the whole plot mosaic, including bare ground, rocks and fallen trunks (nesting resources).

- **Main metric:** Rao's Q ([Rao 1982](https://doi.org/10.1016/0040-5809(82)90004-1); [Rocchini et al. 2017](https://doi.org/10.1016/j.ecolind.2016.07.039); properties in [Rocchini et al. 2024](https://doi.org/10.1007/s12080-024-00587-3)), computed as in the papers:
  - on CHM heights, with absolute distance |hi - hj|;
  - on the green index.
- **Comparison metrics**, as in Torresani et al. 2024:
  - coefficient of variation, on heights and on the green index;
  - Simpson and Berger-Parker, on classes fixed for all plots and rounds, with two class widths;
  - multivariate Rao's Q on the three RGB bands.
- When the soil/rock/vegetation mask is available: whole mosaic compared with vegetation only, first on one or two rounds.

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

1. Is the transect effort comparable across plots and rounds? If not, effort enters as an offset or the counts are standardised.
2. Pan traps: table of counts and zeros by round, plot and trap, to see how much information there is.
3. Richness only if counts and the consistency of identifications allow it.

### 5.3 Exploratory plot

For each plot, the four observations in date order (heterogeneity and transect counts): to see whether the association comes from differences among plots, from changes within a plot over time, or from a seasonal pattern shared by all plots.

### 5.4 Test, only if there is enough variation

- Response: transect counts (Poisson or negative binomial), effort as offset if needed.
- Predictors: one heterogeneity metric at a time, with plot and sampling round as fixed effects.
- P-values by permutation test (Freedman and Lane 1983; Anderson 2001). **Proposed, not yet approved by D. Rocchini.** With one index there are 9 parameters (10 with the negative binomial) on 20 rows; the effect between plots stays descriptive.
- Metrics are compared descriptively, not to select a winner.
- If richness is possible: the two-model scheme of [Lazaro et al. 2016](https://doi.org/10.1111/een.12310) (abundance, then richness with log abundance as covariate).

### 5.5 Second level: Sentinel-2

The same plot-level table is the basis for a later comparison with Sentinel-2 and the Meta map, depending on how many usable pixels fall in each plot (a 600 m plot is 3,600 pixels at 10 m). Proposed conditions: the drone analysis is complete, cloud-free images fall close to the four dates, enough pixels per plot, a Meta map version and the fire history of the plots are available.

## 6. Open points

- Main CHM resolution (10, 25 or 50 cm).
- Whole plot or a strip around the transect walk (there are no GPS tracks yet).
- Choice of the green index.
- DTM under shrubs and next to large rocks.
- Permutation test (proposed); one joint Rao's Q on heights and green index (proposed).

## Where the code is

All the scripts are in [`script/`](script/). They are numbered in the order of the workflow: 01 DTM, 02 check of the DTM, 03 DSM and CHM, 04 check of the CHM. They are split in three folders: `dtm/` (scripts 01 and 02), `chm/` (scripts 03 and 04; script 04 also loads `dtm/02_funzioni_controllo.R`) and `claude_check/`, the tests on synthetic data written by Claude, commented at length in Italian. The files `*_funzioni_*.R` only contain functions and are loaded with `source()` by the other scripts.

| Script | What it does | Reads | Writes |
| --- | --- | --- | --- |
| [`dtm/01_funzioni_dtm.R`](script/dtm/01_funzioni_dtm.R) | Functions for the DTM: list of flights, plot of a flight, returns of the cloud, opening in chunks with the spatial index, chunk size from the memory, lowest points, DTM of a chunk, saving, table of checks | | |
| [`dtm/01_dtm_da_nuvole.R`](script/dtm/01_dtm_da_nuvole.R) | DTM of every plot at 10, 25 and 50 cm, from the flight written in `volo_dtm` (lowest points every 50 cm, then `dsmtin`) | point clouds in `dati/drone/nuvole` | `dati/drone/dtm`: lowest points, DTM, `controlli_dtm.csv` |
| [`claude_check/01_prova_simulata.R`](script/claude_check/01_prova_simulata.R) | Test of script 01 on a synthetic cloud with known terrain: chunks against one block, DTM against the true terrain | none (synthetic) | temporary folder |
| [`dtm/02_funzioni_controllo.R`](script/dtm/02_funzioni_controllo.R) | Functions for the checks: values under points, random points, regression with R2, p-value, mean difference and RMSE, plot with the 1:1 line | | |
| [`dtm/02_controllo_dtm_lidar.R`](script/dtm/02_controllo_dtm_lidar.R) | Check of the drone DTM against the LiDAR DTM of a plot | LiDAR DTM in `dati/drone/lidar`, drone DTM at 50 cm | `dati/drone/controlli`: points, statistics, figure |
| [`chm/03_funzioni_chm.R`](script/chm/03_funzioni_chm.R) | Functions for the DSM and the CHM (DSM = `dsmtin` on all the points, CHM = DSM - DTM, points per pixel as a check) | | |
| [`chm/03_chm_da_nuvole.R`](script/chm/03_chm_da_nuvole.R) | DSM and CHM of every flight at 10, 25 and 50 cm; every flight subtracts the DTM of its plot | point clouds, DTM from script 01 | `dati/drone/dsm`, `risultati/chm`: DSM, CHM, density, `controlli_chm.csv` |
| [`chm/04_controllo_chm_lidar.R`](script/chm/04_controllo_chm_lidar.R) | Check of the drone CHM against the LiDAR CHM on shrub polygons | LiDAR DSM and DTM, shrub polygons, drone CHM at 50 cm | `dati/drone/controlli`: points, statistics, figure |
| [`claude_check/prova_simulata_02_04_CLAUDE.R`](script/claude_check/prova_simulata_02_04_CLAUDE.R) | The four steps in a row on a synthetic scene, with a fake LiDAR that knows the true terrain and surface | none (synthetic) | temporary folder |

Notes:

- The scripts expect the project folder `~/tesi` (`cartella_tesi <- path.expand("~/tesi")` at the top of each script): scripts in `~/tesi/script/` and its subfolders, data in `~/tesi/dati/`. To run them elsewhere, change that line. The drone data are not in this repository (ANTENNA data, not published).
- R 4.6, packages `lidR` 4.3.4, `terra`, `sf`, `rlas`. The names of functions, variables and messages are in Italian; the comments are in English.
- The scripts and the synthetic scenes (a wavy terrain with dome-shaped shrubs, 150 points per m2) were written with Claude (Opus 5.5). They test the code, not how it will go on Lesvos. On the synthetic scene the DTM in chunks gives the same lowest points as the whole cloud, the DTM on bare ground is about 2.5 cm below the true terrain, and under shrubs 2 m wide and 1 m high it rises on average by 0.37 m (tests of 18 December 2026).
- Method: Torresani M., Rocchini D., Ceola G. et al. (2024). Grassland vertical height heterogeneity predicts flower and bee diversity: an UAV photogrammetric approach. *Scientific Reports* 14: 809. https://doi.org/10.1038/s41598-023-50308-9
