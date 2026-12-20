#02_funzioni_controllo.R: functions to check DTM and CHM of the drone with a LiDAR, as Torresani et al. 2024 (p. 5) -> https://doi.org/10.1038/s41598-023-50308-9
#DTM: random points (10 per area), linear regression between the drone DTM and the LiDAR DTM, with R2 and p-value
#CHM: one random point on every vegetation patch visible in both CHMs, same regression
#the check is at 50 cm, the resolution of the LiDAR models of the paper
#in addition to the paper (proposal V14 of the drone flights document, approved on 18 December 2026): mean difference (drone - LiDAR) and RMSE in meters, next to R2 and p-value
#a mean difference almost equal in all the points can mean different vertical references between drone and LiDAR (question V5)
#terra for rasters and vectors -> https://rspatial.github.io/terra/
library(terra)

#value of a raster under every point
valori_nei_punti <- function(r, punti) {
  #project brings the points in the crs of the raster, extract with "simple" takes the value of the pixel that contains the point, no interpolation -> https://rspatial.github.io/terra/reference/extract.html
  #column 1 is the number of the point, column 2 the value
  extract(r, project(punti, crs(r)), method = "simple")[, 2]
}

#n random points where all the rasters have a value
punti_a_caso <- function(riferimento, altri, n, seme) {
  #same seed = same points every time
  set.seed(seme)
  #spatSample picks random pixels with a value (na.rm = TRUE) and gives the coordinates (xy = TRUE); we take more than needed, because some can fall outside the other rasters -> https://rspatial.github.io/terra/reference/sample.html
  candidati <- spatSample(riferimento, size = n * 50, method = "random",
                          na.rm = TRUE, xy = TRUE)
  punti <- vect(candidati[, c("x", "y")], geom = c("x", "y"), crs = crs(riferimento))
  buoni <- rep(TRUE, nrow(candidati))
  #keep only the points where every drone DTM has a value too
  for (r in altri) buoni <- buoni & !is.na(valori_nei_punti(r, punti))
  if (sum(buoni) < n)
    stop("Solo ", sum(buoni), " punti comuni a tutti i raster: controllare che si sovrappongano.")
  #the first n good points
  punti[which(buoni)[seq_len(n)]]
}

#linear regression drone ~ LiDAR and statistics
confronto <- function(drone, lidar) {
  #only the points with both values
  ok <- !is.na(drone) & !is.na(lidar)
  #linear regression (Torresani, p. 5)
  modello <- lm(drone[ok] ~ lidar[ok])
  s <- summary(modello)
  data.frame(
    n            = sum(ok),
    #R2 and p-value of the slope, as in Torresani
    r2           = s$r.squared,
    p_value      = coef(s)[2, 4],
    intercetta   = coef(modello)[[1]],
    pendenza     = coef(modello)[[2]],
    #in addition to the paper: drone - LiDAR in meters, and the RMSE
    scarto_medio = mean(drone[ok] - lidar[ok]),
    rmse         = sqrt(mean((drone[ok] - lidar[ok])^2))
  )
}

#plot of drone against LiDAR, with the 1:1 line
grafico_confronto <- function(punti, file, titolo, etichetta) {
  #PNG image
  png(file, width = 1600, height = 1600, res = 200)
  plot(punti$lidar, punti$drone, pch = 19, col = factor(punti$nome),
       xlab = paste(etichetta, "LiDAR (m)"), ylab = paste(etichetta, "drone (m)"),
       main = titolo, asp = 1)
  #1:1 line: where the points should be
  abline(0, 1, lty = 2)
  legend("topleft", legend = levels(factor(punti$nome)),
         col = seq_along(levels(factor(punti$nome))), pch = 19, bty = "n")
  #closes and saves the file
  invisible(dev.off())
}

#drone DTM against the LiDAR DTM
#file_dtm_lidar = LiDAR DTM raster, file_dtm_drone = named vector: name -> file of the DTM at 50 cm (usually one, the DTM of the plot), n_punti = random points (Torresani: 10 per area)
#if there is more than one DTM, the same points are used for all
controllo_dtm <- function(file_dtm_lidar, file_dtm_drone, n_punti = 10, seme = 2026) {
  lidar <- rast(file_dtm_lidar)
  #one raster per flight
  droni <- lapply(file_dtm_drone, rast)
  punti <- punti_a_caso(lidar, droni, n_punti, seme)
  #coordinates of the points
  xy <- crds(punti)
  tabella <- list(); statistiche <- list()
  for (v in names(droni)) {
    d <- valori_nei_punti(droni[[v]], punti)
    l <- valori_nei_punti(lidar, punti)
    tabella[[v]]     <- data.frame(nome = v, x = xy[, 1], y = xy[, 2], drone = d, lidar = l)
    statistiche[[v]] <- cbind(nome = v, confronto(d, l))
  }
  list(punti = do.call(rbind, tabella), statistiche = do.call(rbind, statistiche))
}

#drone CHM against the LiDAR CHM, on the shrubs
#file_dsm_lidar, file_dtm_lidar = DSM and DTM of the LiDAR (same grid), file_chm_drone = named vector: flight name -> file of the CHM at 50 cm,
#file_arbusti = polygons of the vegetation patches visible in both CHMs, drawn in QGIS (Torresani: "multi-annual visible vegetation-patch"), one random point in each
controllo_chm <- function(file_dsm_lidar, file_dtm_lidar, file_chm_drone,
                          file_arbusti, seme = 2026) {
  dsm_l <- rast(file_dsm_lidar); dtm_l <- rast(file_dtm_lidar)
  if (!compareGeom(dsm_l, dtm_l, stopOnError = FALSE))
    stop("DSM e DTM del LiDAR non hanno la stessa griglia: chiedere come sono stati fatti.")
  #CHM of the LiDAR
  chm_l <- dsm_l - dtm_l
  #the polygons drawn in QGIS
  arbusti <- vect(file_arbusti)
  set.seed(seme)
  #one random point inside every polygon (Torresani: one point per patch)
  punti <- do.call(rbind, lapply(seq_len(nrow(arbusti)), function(i)
    spatSample(arbusti[i], size = 1, method = "random")))
  xy <- crds(punti)
  tabella <- list(); statistiche <- list()
  for (v in names(file_chm_drone)) {
    d <- valori_nei_punti(rast(file_chm_drone[[v]]), punti)
    l <- valori_nei_punti(chm_l, punti)
    tabella[[v]]     <- data.frame(nome = v, x = xy[, 1], y = xy[, 2], drone = d, lidar = l)
    statistiche[[v]] <- cbind(nome = v, confronto(d, l))
  }
  list(punti = do.call(rbind, tabella), statistiche = do.call(rbind, statistiche))
}
