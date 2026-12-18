#02_controllo_dtm_lidar.R: check of the drone DTM (script 01) with the DTM of a LiDAR, as Torresani et al. 2024 (p. 5) -> https://doi.org/10.1038/s41598-023-50308-9
#random points, linear regression drone ~ LiDAR, R2 and p-value, at 50 cm; in addition mean difference and RMSE (proposal V14)
#the LiDAR is ONLY for checking: it does not enter in the DTM (questions V6, V14)
#if it covers only one plot, the four dates of that plot are checked with the same points (the ground does not change between March and June)
#needs dati/drone/lidar/<plot>_dtm_lidar.tif and the drone DTMs dati/drone/dtm/<plot>_t<turn>_dtm_50cm.tif (script 01)
#gives in dati/drone/controlli/: controllo_dtm_<plot>_punti.csv, _statistiche.csv and .png (drone against LiDAR with the 1:1 line)
cartella_tesi <- path.expand("~/tesi")
#etichetta_cm is in the first file of functions
source(file.path(cartella_tesi, "script/01_funzioni_dtm.R"))
source(file.path(cartella_tesi, "script/02_funzioni_controllo.R"))

#1. parameters
#name of the plot covered by the LiDAR (for example "Chita"): to write when ANTENNA answers question V6; the flights of the plot are the DTMs whose name starts with it
plot_lidar <- NA

#Torresani et al. 2024 (p. 5) check at 50 cm, the resolution of the LiDAR
risoluzione <- 0.50

#10 random points per area (Torresani et al. 2024, p. 5)
n_punti <- 10

#seed of the random numbers: same seed, same points
seme <- 2026

#all in dati/: ANTENNA data not published, out of git
cartella_dtm      <- file.path(cartella_tesi, "dati/drone/dtm")
cartella_lidar    <- file.path(cartella_tesi, "dati/drone/lidar")
cartella_controlli <- file.path(cartella_tesi, "dati/drone/controlli")

#2. input files
#stop if the plot is not written
if (is.na(plot_lidar))
  stop("Scrivere in plot_lidar il nome del plot coperto dal LiDAR (domanda V6).")

file_lidar <- file.path(cartella_lidar, paste0(plot_lidar, "_dtm_lidar.tif"))
if (!file.exists(file_lidar)) stop("Manca il DTM del LiDAR: ", file_lidar)

#the drone DTMs of that plot, at the resolution of the check
file_drone <- list.files(cartella_dtm, full.names = TRUE,
                         pattern = paste0("^", plot_lidar, ".*_dtm_", etichetta_cm(risoluzione), "\\.tif$"))
if (length(file_drone) == 0) stop("Nessun DTM del drone per il plot ", plot_lidar, " in ", cartella_dtm)
#the name of every element is the name of the flight
names(file_drone) <- sub(paste0("_dtm_", etichetta_cm(risoluzione), "\\.tif$"), "", basename(file_drone))
message("Controllo di ", length(file_drone), " DTM: ", paste(names(file_drone), collapse = ", "))

#3. check and save
risultato <- controllo_dtm(file_lidar, file_drone, n_punti = n_punti, seme = seme)

dir.create(cartella_controlli, showWarnings = FALSE, recursive = TRUE)
#base name of the output files
base <- file.path(cartella_controlli, paste0("controllo_dtm_", plot_lidar))
write.csv(risultato$punti, paste0(base, "_punti.csv"), row.names = FALSE)
write.csv(risultato$statistiche, paste0(base, "_statistiche.csv"), row.names = FALSE)
grafico_confronto(risultato$punti, paste0(base, ".png"),
                  titolo = paste("DTM drone e LiDAR, plot", plot_lidar), etichetta = "DTM")

print(risultato$statistiche)
