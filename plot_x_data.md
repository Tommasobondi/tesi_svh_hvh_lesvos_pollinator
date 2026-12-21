# Analysis outline - plot × date design

## Research question

- Does vegetation heterogeneity measured by drone, in height (Height Variation Hypothesis; [Torresani et al. 2020](https://doi.org/10.1016/j.ecolind.2020.106520)) and in colour (Spectral Variation Hypothesis; [Rocchini et al. 2004](https://doi.org/10.1016/j.actao.2004.03.008)), explain pollinator abundance in mediterranean landscape (and, if the data allow, richness)?
- Second level, if there is time: at which resolution the relationship gets lost going from drone to satellite (Sentinel-2)?

## Design

- 5 plots of 600 × 600 m ([Papadopoulou et al. 2026](https://doi.org/10.5194/ica-abs-12-109-2026)).
- 4 sampling rounds for each plot, and in each round the drone flight, the transect walk across the plot and the pan trap collection were done on the same day.
- Unit of analysis: plot × round, so 20 observations, that are 4 repeated measures on each of the 5 plots.
- Main analysis: the transect counts at plot level are the main response. The pan traps are a separate and exploratory comparison, starting from a table of counts and zeros by round, plot and station. The two methods can catch different groups of bees, and this is a difference to describe.

## Data

### Pollinators

- Transects and Pan traps: 248 individuals + 99, identified to genus and when possible to species.
- Pan traps (separate exploratory comparison): 9 stations for each plot (the 3 coloured bowls of a station count as one trap), 99 individuals, only bees, plus 6 records without a count still to clarify.
- Survey effort: all the walks were done with sun, above 18 °C and with almost no wind, and the collectors changed after the first two rounds, so the effect of the observer and the one of the season can not be separated, and this is a limit to describe. The precise values, time and length of each transect and the day the pan traps were set, are coming from the person who coordinated the fieldwork. No bowls were lost or damaged.

### Drone

- RGB flights at 100 m over the whole plot (about 3 cm), calibrated for the light. The lab has the point clouds and the DSMs but no DTM, so the DTM is built from the point clouds with the lowest points every 50 cm, as in Torresani et al. 2024 (for now: the vegetation here is very different from the grasslands of the paper, so the selection of the ground points at 50 cm is tried first on one plot, and only after on all the five plots).
- Still to know: density and ground classification of the point clouds, errors and vertical reference (the test flight is in RTK with heights on the ellipsoid).
- Test flight: it is used only to check that the code runs, while waiting for the point clouds of the lab.
- Soil/rock/vegetation mask: not there yet.

### Satellite (second level, if time allows)

- Sentinel-2 L2A (10 m), the scene closest to each round.
- Canopy height map ([Tolan et al. 2024](https://doi.org/10.1016/j.rse.2023.113888)), updated with dNBR (a big if, probably it will not work).

## Processing of drone data

### Canopy height model

1. One DTM for each plot, from the point cloud of the round whose orthomosaic shows more bare ground (lowest points every 50 cm, then triangulation with `dsmtin` in lidR), used for all four rounds, so the changes in the CHM between rounds come from the vegetation and not from the terrain. Before, check that the four rounds and the DTM have the same vertical reference and are aligned in height on stable surfaces.
2. Where there is a LiDAR (probably over parts of the plots), check the DTM and the CHM against it as in Torresani et al. 2024, where the data overlap and mostly around the larger rocks, before reading the heights.
3. CHM = DSM − DTM, with the DSM from the point cloud of each flight, at 10, 25 and 50 cm; one resolution will be the main one for the models (still open).

### Green index

- A green index from the RGB orthomosaic of each round (which one is still to choose from the literature).

### Heterogeneity metrics, whole mosaic

- Computed on the whole plot mosaic, with bare ground, rocks and fallen trunks inside, because they are nesting resources.
- **Main metric:** Rao's Q ([Rocchini et al. 2017](https://doi.org/10.1016/j.ecolind.2016.07.039)):
  - on CHM heights, with absolute distance |hᵢ − hⱼ|;
  - on the green index.
- **Comparison metrics**, as in [Torresani et al. 2024](https://doi.org/10.1038/s41598-023-50308-9):
  - coefficient of variation, on heights and on the green index;
  - Simpson and Berger-Parker, on classes fixed for all plots and rounds (height classes for HVH, green index classes for SVH), with two class widths;
  - multivariate Rao's Q on the three RGB bands (SVH).
- When the mask will be there: whole mosaic against vegetation only.

## Analysis

### First table: one row per plot and round

| Column | Content | Source |
|---|---|---|
| plot | plot name | ANTENNA |
| round | sampling round (1-4) | ANTENNA |
| date | day of flight, transect and pan trap collection | ANTENNA |
| flight_time, flight_id | matching drone flight | lab |
| transect_individuals | number of individuals counted on the transect | ANTENNA |
| transect_start_time, transect_duration_min, transect_length_m | survey effort | ANTENNA |
| transect_observer, weather_* | collector and survey conditions | ANTENNA |
| pantrap_individuals, pantrap_traps_zero, pantrap_exposure_days | pan trap counts, stations with zero catches, exposure | ANTENNA |
| rao_hvh_heights, rao_svh_greenness_index | main metrics, after the processing | drone processing |

### Checks before any model

1. Is the transect effort comparable between plots and rounds? The duration and length of the transects and the day the pan traps were set are still to confirm.
2. Rounds without transect records: if the walk was done they are zeros, if it was not done they are missing data.
3. Pan traps: table of counts and zeros by round, plot and station, to see how much information there is.
4. Richness only if the counts and the consistency of the identifications allow it.

### Exploratory plot

- For each plot the four observations in date order, heterogeneity and transect counts.
- To see if the association comes from differences between plots, from changes inside a plot over time, or from a seasonal pattern common to all plots.

### Model, if there is enough variation

- Response: transect counts, with the effort as offset if needed.
- Predictors: one heterogeneity index at a time, plus plot and sampling round as fixed effects.
- Then a check leaving out the survey where one single species dominates.
- If richness is possible: the two-model scheme of [Lázaro et al. 2016](https://doi.org/10.1111/een.12310) (abundance, then richness).

### Second level: Sentinel-2

- To discuss after the first results of the drone; for now the focus is on the Rao's Q of heights and green index on the whole mosaic.
- The same plot-level table is the base for a later comparison with Sentinel-2, depending on how many usable pixels fall inside each plot.

## Main open points

- Main CHM resolution (10, 25 or 50 cm).
- Choice of the green index.
