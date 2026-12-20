#04_controllo_chm_lidar.R: check of the drone CHM (script 03) with the CHM of a LiDAR, as Torresani et al. 2024 (p. 5) -> https://doi.org/10.1038/s41598-023-50308-9
#one random point on every vegetation patch visible in both CHMs, linear regression drone ~ LiDAR, R2 and p-value, at 50 cm; in addition mean difference and RMSE (proposal V14)
#the LiDAR is ONLY for checking (V6, V14). NB the season: if the LiDAR has a different date from the flights, choose woody shrubs that do not change height (Torresani et al. 2024, p. 6: the season matters)
#needs in dati/drone/lidar: <plot>_dsm_lidar.tif and <plot>_dtm_lidar.tif (DSM and DTM of the LiDAR), <plot>_arbusti.gpkg (polygons of the patches visible in both CHMs, drawn in QGIS);
#and the drone CHM risultati/chm/<plot>_t<turn>_chm_50cm.tif (script 03)
#gives in dati/drone/controlli/: controllo_chm_<plot>_punti.csv, _statistiche.csv and .png
cartella_tesi <- path.expand("~/tesi")
#etichetta_cm is in the first file of functions
source(file.path(cartella_tesi, "script/dtm/01_funzioni_dtm.R"))
source(file.path(cartella_tesi, "script/dtm/02_funzioni_controllo.R"))

#1. parameters
#name of the plot covered by the LiDAR (question V6), for example "Chita"; check at 50 cm (Torresani p. 5); same seed = same points
plot_lidar  <- NA
risoluzione <- 0.50
seme        <- 2026

cartella_chm       <- file.path(cartella_tesi, "risultati/chm")
cartella_lidar     <- file.path(cartella_tesi, "dati/drone/lidar")
cartella_controlli <- file.path(cartella_tesi, "dati/drone/controlli")

#2. input files
if (is.na(plot_lidar))
  stop("Scrivere in plot_lidar il nome del plot coperto dal LiDAR (domanda V6).")

file_dsm_l   <- file.path(cartella_lidar, paste0(plot_lidar, "_dsm_lidar.tif"))
file_dtm_l   <- file.path(cartella_lidar, paste0(plot_lidar, "_dtm_lidar.tif"))
file_arbusti <- file.path(cartella_lidar, paste0(plot_lidar, "_arbusti.gpkg"))
for (f in c(file_dsm_l, file_dtm_l, file_arbusti))
  if (!file.exists(f)) stop("Manca il file: ", f)

#the drone CHMs of the plot, at the resolution of the check
file_drone <- list.files(cartella_chm, full.names = TRUE,
                         pattern = paste0("^", plot_lidar, ".*_chm_", etichetta_cm(risoluzione), "\\.tif$"))
if (length(file_drone) == 0) stop("Nessun CHM del drone per il plot ", plot_lidar, " in ", cartella_chm)
names(file_drone) <- sub(paste0("_chm_", etichetta_cm(risoluzione), "\\.tif$"), "", basename(file_drone))
message("Controllo di ", length(file_drone), " CHM: ", paste(names(file_drone), collapse = ", "))

#3. check and save
risultato <- controllo_chm(file_dsm_l, file_dtm_l, file_drone, file_arbusti, seme = seme)

dir.create(cartella_controlli, showWarnings = FALSE, recursive = TRUE)
base <- file.path(cartella_controlli, paste0("controllo_chm_", plot_lidar))
write.csv(risultato$punti, paste0(base, "_punti.csv"), row.names = FALSE)
write.csv(risultato$statistiche, paste0(base, "_statistiche.csv"), row.names = FALSE)
grafico_confronto(risultato$punti, paste0(base, ".png"),
                  titolo = paste("CHM drone e LiDAR, plot", plot_lidar), etichetta = "CHM")

print(risultato$statistiche)
