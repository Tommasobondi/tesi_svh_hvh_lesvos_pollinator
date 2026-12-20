#prova_simulata_02_04.R: test of the four steps in a row on an invented scene: DTM (01), check of the DTM (02), CHM (03), check of the CHM (04)
#in place of the LiDAR there is a "fake LiDAR" that knows the true terrain and surface, at 50 cm
#it checks the CODE, not how it will go in Lesvos; the scene is the same of 01_prova_simulata.R (all hypotheses, not data)
cartella_tesi <- path.expand("~/tesi")
#it loads also 01_funzioni_dtm.R
source(file.path(cartella_tesi, "script/03_funzioni_chm.R"))
source(file.path(cartella_tesi, "script/02_funzioni_controllo.R"))

set.seed(2026)
#temporary folder of R, deleted when R closes
cartella_prova <- file.path(tempdir(), "prova_02_04")
for (d in c("nuvole", "dtm", "dsm", "chm", "lidar"))
  dir.create(file.path(cartella_prova, d), showWarnings = FALSE, recursive = TRUE)

#1. the invented scene (as in 01_prova_simulata.R)
x0 <- 440000; y0 <- 4340000; lato <- 120; densita <- 150
terreno <- function(x, y)
  200 + 0.08 * (x - x0) + 0.03 * (y - y0) + 1.5 * sin((x - x0) / 15) * cos((y - y0) / 20)
arbusti <- data.frame(
  x = x0 + runif(100, 5, lato - 5), y = y0 + runif(100, 5, lato - 5),
  raggio  = rep(c(0.2, 1.0), times = c(60, 40)),
  altezza = rep(c(0.3, 1.0), times = c(60, 40)),
  tipo    = rep(c("piccolo", "grande"), times = c(60, 40)))
#true height of the vegetation at every point
altezza_arbusti <- function(x, y) {
  h <- numeric(length(x))
  for (k in seq_len(nrow(arbusti))) {
    a <- arbusti[k, ]
    vicini <- which(abs(x - a$x) < a$raggio & abs(y - a$y) < a$raggio)
    d2 <- ((x[vicini] - a$x)^2 + (y[vicini] - a$y)^2) / a$raggio^2
    h[vicini] <- pmax(h[vicini], ifelse(d2 < 1, a$altezza * (1 - d2), 0))
  }
  h
}
n <- lato^2 * densita
x <- x0 + runif(n, 0, lato); y <- y0 + runif(n, 0, lato)
z <- terreno(x, y) + altezza_arbusti(x, y) + rnorm(n, 0, 0.015)
las <- senza_avviso_ritorni(LAS(data.frame(X = x, Y = y, Z = z, ReturnNumber = 0L)))
st_crs(las) <- 32635
senza_avviso_ritorni(writeLAS(las, file.path(cartella_prova, "nuvole", "simulato_t1.laz")))
rm(las, x, y, z); invisible(gc())

#2. scripts 01 and 03: DTM and CHM (in chunks of 50 m, to test the chunks)
voli <- elenca_voli(file.path(cartella_prova, "nuvole"))
#one DTM per plot: the flight "simulato_t1" makes the DTM of the plot "simulato"
c01 <- dtm_da_nuvola(voli$percorso, plot_del_volo(voli$volo), lato_blocco = 50,
                     cartella_dtm = file.path(cartella_prova, "dtm"))
file_dtm <- function(r) file.path(cartella_prova, "dtm", paste0("simulato_dtm_", etichetta_cm(r), ".tif"))
#the three DTMs have the name of the plot
stopifnot(all(file.exists(file_dtm(c(0.1, 0.25, 0.5)))))
c03 <- chm_da_nuvola(voli$percorso, voli$volo, file_dtm, lato_blocco = 50,
                     cartella_dsm = file.path(cartella_prova, "dsm"),
                     cartella_chm = file.path(cartella_prova, "chm"))
print(c03[, c("risoluzione_cm", "dtm_usato", "densita_punti_m2", "perc_pixel_vuoti",
              "perc_negativi", "chm_mediana", "chm_p99", "chm_max")])

#3. the "fake LiDAR": true DTM and DSM at 50 cm, and the polygons of the shrubs
#empty raster of 50 cm on the scene
modello <- rast(ext(x0, x0 + lato, y0, y0 + lato), resolution = 0.5, crs = "EPSG:32635")
xy <- xyFromCell(modello, seq_len(ncell(modello)))
dtm_l <- setValues(modello, terreno(xy[, 1], xy[, 2]))
dsm_l <- setValues(modello, terreno(xy[, 1], xy[, 2]) + altezza_arbusti(xy[, 1], xy[, 2]))
writeRaster(dtm_l, file.path(cartella_prova, "lidar", "simulato_dtm_lidar.tif"), overwrite = TRUE)
writeRaster(dsm_l, file.path(cartella_prova, "lidar", "simulato_dsm_lidar.tif"), overwrite = TRUE)
#the "patches" drawn in QGIS: here the central half of every shrub, where also the fake LiDAR (at 50 cm) sees the shrub
poligoni <- buffer(vect(arbusti, geom = c("x", "y"), crs = "EPSG:32635"), width = arbusti$raggio * 0.5)
writeVector(poligoni, file.path(cartella_prova, "lidar", "simulato_arbusti.gpkg"), overwrite = TRUE)

#4. scripts 02 and 04: the checks
r02 <- controllo_dtm(file.path(cartella_prova, "lidar", "simulato_dtm_lidar.tif"),
                     c(simulato = file_dtm(0.5)), n_punti = 10)
cat("\nControllo DTM (10 punti a caso, come Torresani):\n"); print(r02$statistiche)

r04 <- controllo_chm(file.path(cartella_prova, "lidar", "simulato_dsm_lidar.tif"),
                     file.path(cartella_prova, "lidar", "simulato_dtm_lidar.tif"),
                     c(simulato_t1 = file.path(cartella_prova, "chm", "simulato_t1_chm_50cm.tif")),
                     file.path(cartella_prova, "lidar", "simulato_arbusti.gpkg"))
cat("\nControllo CHM (un punto per arbusto, come Torresani):\n"); print(r04$statistiche)
#CHM drone / CHM LiDAR, median for every type of shrub
p <- r04$punti; p$tipo <- arbusti$tipo
cat("\nCHM drone / CHM LiDAR, mediana per tipo di arbusto:\n")
print(tapply(p$drone / p$lidar, p$tipo, median, na.rm = TRUE))

grafico_confronto(r04$punti, file.path(cartella_prova, "controllo_chm.png"), "prova", "CHM")
stopifnot(file.exists(file.path(cartella_prova, "controllo_chm.png")))
cat("\nGrafico scritto: ok\n")
