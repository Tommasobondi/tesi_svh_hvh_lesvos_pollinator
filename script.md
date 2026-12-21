# Scripts: map and order

All the scripts are in R. The paths start from `~/tesi`, the project folder, and the data are not in this repository (ANTENNA 2025 data, not published).

## Map

```
dtm/            terrain model and its check
  01_funzioni_dtm.R         functions for the DTM, used also by chm/
  01_dtm_da_nuvole.R        DTM of every plot
  02_funzioni_controllo.R   functions for the checks with the LiDAR, used also by chm/04
  02_controllo_dtm_lidar.R  check of the DTM with the LiDAR
chm/            surface model, canopy height model and its check
  03_funzioni_chm.R         functions for DSM and CHM (loads 01_funzioni_dtm.R)
  03_chm_da_nuvole.R        DSM and CHM of every flight
  04_controllo_chm_lidar.R  check of the CHM with the LiDAR
claude_check/   tests on synthetic point clouds, written and run by Claude
  01_prova_simulata.R            test of the DTM functions
  prova_simulata_02_04_CLAUDE.R  test of the four steps in a row
figure/
  fig_schema_plot_turni_SUPERVISED_CODED_CLAUDE.R  figure of the plot × round design
```

## Order

The files `_funzioni_` only hold functions, the other scripts load them with `source()` and are the ones to run, in this order:

| Step | Script | Needs | Gives |
|---|---|---|---|
| 1 | [`dtm/01_dtm_da_nuvole.R`](dtm/01_dtm_da_nuvole.R) | point clouds in `dati/drone/nuvole`, one per flight (`<plot>_t<round>`), and in `volo_dtm` the flight of each plot with more bare ground | `<plot>_dtm_<r>cm.tif` at 10, 25 and 50 cm, lowest points, table of checks |
| 2 | [`dtm/02_controllo_dtm_lidar.R`](dtm/02_controllo_dtm_lidar.R) | DTM of step 1 at 50 cm and the LiDAR DTM of the plot it covers | points, R2, p-value, mean difference and RMSE, plot drone against LiDAR |
| 3 | [`chm/03_chm_da_nuvole.R`](chm/03_chm_da_nuvole.R) | point clouds and DTM of step 1 | DSM, CHM = DSM − DTM and points per pixel for every flight at 10, 25 and 50 cm, table of checks |
| 4 | [`chm/04_controllo_chm_lidar.R`](chm/04_controllo_chm_lidar.R) | CHM of step 3 at 50 cm, LiDAR DSM and DTM, shrub patches drawn in QGIS | same check as step 2, on the vegetation |

Steps 2 and 4 run only where there is a LiDAR. Without the LiDAR the order is 1 then 3.

The method is the one of [Torresani et al. 2024](https://doi.org/10.1038/s41598-023-50308-9) (p. 4-5): lowest points every 50 cm and `rasterize_canopy` with `dsmtin` of lidR for the DTM, all the points with `dsmtin` for the DSM, random points and linear regression for the checks. One DTM for each plot, made once and used for the four rounds.

The tests in `claude_check/` can run before the real data, they build a synthetic scene where the true terrain is known: they check the code, not how it goes on Lesvos.

## Still to write

Green index, heterogeneity metrics (Rao's Q and the comparison metrics), masks, the plot × round table and the models (see [`plot_x_data.md`](plot_x_data.md)).
