#01_prova_simulata.R: test of the functions of 01_funzioni_dtm.R on an invented cloud, where the true terrain is known
#it checks the CODE until the real clouds arrive, it does not say how it will go in Lesvos
#invented scene: 120 x 120 m, sloping and wavy terrain, 60 small shrubs (40 cm wide, 30 cm high) and 40 big ones (2 m wide, 1 m high), dome shaped
#150 points/m2 like photogrammetry (only the surface seen from above, under the shrubs the ground is not seen), noise of 1.5 cm in elevation (vertical resolution of about 15 mm in Torresani et al. 2024, p. 4), ReturnNumber = 0
#three checks: A) lowest points in chunks of 50 m and in one block must be equal, B) DTM in chunks and in one block, C) DTM against the true terrain
cartella_tesi <- path.expand("~/tesi")
source(file.path(cartella_tesi, "script/01_funzioni_dtm.R"))

#set.seed fixes the random numbers: the test gives always the same result
set.seed(2026)

#tempdir() is a temporary folder of R, deleted when R closes: the test leaves no files in the thesis
cartella_prova <- file.path(tempdir(), "prova_dtm")
for (d in c("nuvole", "blocchi", "unico"))
  dir.create(file.path(cartella_prova, d), showWarnings = FALSE, recursive = TRUE)

#1. the invented scene
#starting coordinates in UTM 35N (EPSG:32635), more or less where Lesvos is
x0 <- 440000; y0 <- 4340000
lato <- 120
densita <- 150

#terrain: elevation of 200 m, slope of 8% and 3%, plus waves of +-1.5 m
terreno <- function(x, y) {
  200 + 0.08 * (x - x0) + 0.03 * (y - y0) +
    1.5 * sin((x - x0) / 15) * cos((y - y0) / 20)
}

#shrubs: random positions, radius, height and type
arbusti <- data.frame(
  x = x0 + runif(100, 5, lato - 5),
  y = y0 + runif(100, 5, lato - 5),
  raggio  = rep(c(0.2, 1.0), times = c(60, 40)),
  altezza = rep(c(0.3, 1.0), times = c(60, 40)),
  tipo    = rep(c("piccolo", "grande"), times = c(60, 40))
)

#2,160,000 points
n <- lato^2 * densita
#random uniform positions
x <- x0 + runif(n, 0, lato)
y <- y0 + runif(n, 0, lato)
#height of the vegetation at every point (0 = ground)
h <- numeric(n)
for (k in seq_len(nrow(arbusti))) {
  a <- arbusti[k, ]
  #only the points in the square around the shrub, much faster
  vicini <- which(abs(x - a$x) < a$raggio & abs(y - a$y) < a$raggio)
  #squared distance from the center, divided by the squared radius
  d2 <- ((x[vicini] - a$x)^2 + (y[vicini] - a$y)^2) / a$raggio^2
  #dome: full height at the center, zero at the border; pmax keeps the highest where two shrubs overlap
  h[vicini] <- pmax(h[vicini], ifelse(d2 < 1, a$altezza * (1 - d2), 0))
}
#surface seen from above + noise
z <- terreno(x, y) + h + rnorm(n, 0, 0.015)

#LAS builds a point cloud object for lidR
las <- senza_avviso_ritorni(LAS(data.frame(X = x, Y = y, Z = z, ReturnNumber = 0L)))
#the crs must be assigned like this: passed inside LAS(..., crs = ) it stays in memory but it is not written in the file (tested)
st_crs(las) <- 32635
#writeLAS writes the compressed cloud (.laz)
senza_avviso_ritorni(writeLAS(las, file.path(cartella_prova, "nuvole", "simulato.laz")))
#then we take it out of the memory
rm(las, x, y, z, h); invisible(gc())

#2. processing: in chunks of 50 m and in one block only
voli <- elenca_voli(file.path(cartella_prova, "nuvole"))
#stopifnot stops with an error if the condition is false
stopifnot(nrow(voli) == 1, voli$volo == "simulato")

#runs dtm_da_nuvola on the invented flight
esegui <- function(sottocartella, lato_blocco) {
  dtm_da_nuvola(voli$percorso, voli$volo, lato_blocco = lato_blocco,
                cartella_dtm = file.path(cartella_prova, sottocartella))
}
#3 x 3 chunks of 50 m
controlli_blocchi <- esegui("blocchi", 50)
#one chunk that contains everything: it gives the same numbers as the whole cloud loaded in memory (tested on 18 December 2026), so it is the reference for A and B
controlli_unico   <- esegui("unico", 1000)
print(controlli_blocchi[, c("risoluzione_cm", "n_punti", "n_punti_bassi", "ritorni",
                            "epsg", "pixel_validi", "dtm_min", "dtm_max", "minuti")])

#3. check A: same lowest points?
#every point as a text "X Y Z", in order
chiavi <- function(sottocartella) {
  p <- senza_avviso_ritorni(readLAS(file.path(cartella_prova, sottocartella,
                                              "simulato_punti_bassi.laz")))
  sort(paste(p$X, p$Y, p$Z))
}
kb <- chiavi("blocchi"); ku <- chiavi("unico")
#the numbers of points and TRUE if they are identical
cat(sprintf("\nA. Punti bassi: %d a blocchi, %d in un blocco, identici: %s\n",
            length(kb), length(ku), identical(kb, ku)))

#4. check B: DTM in chunks against one block
#expected causes of difference:
#at 10 cm, points exactly on the border of a pixel: 0.1 is not exact in binary, so the chosen pixel depends on where the grid of the chunk starts (not at 25 and 50 cm: 0.25 and 0.5 are exact)
#on the outer border of the cloud, the longer triangles of the single triangulation, that a chunk does not see
cat("\nB. DTM a blocchi (50 m) contro blocco unico\n")
for (r in c(0.10, 0.25, 0.50)) {
  nome <- paste0("simulato_dtm_", etichetta_cm(r), ".tif")
  a <- rast(file.path(cartella_prova, "blocchi", nome))
  b <- rast(file.path(cartella_prova, "unico", nome))
  #same grid (it stops if not)
  stopifnot(compareGeom(a, b))
  va <- values(a, mat = FALSE); vb <- values(b, mat = FALSE)
  #difference in meters, pixel by pixel
  d  <- abs(va - vb)
  na_diversi <- which(is.na(va) != is.na(vb))
  #where the empty pixels are, in only one of the two
  xy <- xyFromCell(a, na_diversi)
  dist_bordo <- pmin(xy[, 1] - x0, x0 + lato - xy[, 1], xy[, 2] - y0, y0 + lato - xy[, 2])
  cat(sprintf("  %5s: pixel diversi %.3f%%, massimo %.1f mm; vuoti diversi %d (entro %.1f m dal bordo)\n",
              etichetta_cm(r), 100 * mean(d > 1e-6, na.rm = TRUE),
              1000 * max(d, na.rm = TRUE), length(na_diversi),
              if (length(na_diversi)) max(dist_bordo) else 0))
}

#5. check C: DTM against the true terrain
#distance of every pixel from the border of the nearest shrub (negative = inside)
distanza_arbusti <- function(xy) {
  dmin <- rep(Inf, nrow(xy))
  for (k in seq_len(nrow(arbusti)))
    dmin <- pmin(dmin, sqrt((xy[, 1] - arbusti$x[k])^2 +
                              (xy[, 2] - arbusti$y[k])^2) - arbusti$raggio[k])
  dmin
}
#in which shrub every pixel falls (0 = none)
dentro_arbusto <- function(xy) {
  quale <- integer(nrow(xy))
  for (k in seq_len(nrow(arbusti)))
    quale[(xy[, 1] - arbusti$x[k])^2 + (xy[, 2] - arbusti$y[k])^2 < arbusti$raggio[k]^2] <- k
  quale
}

#DTM minus true terrain (meters): mean and RMSE, under the shrubs also the maximum
cat("\nC. DTM meno terreno vero (metri): media e RMSE; sotto gli arbusti anche il massimo\n")
for (r in c(0.10, 0.25, 0.50)) {
  dtm <- rast(file.path(cartella_prova, "blocchi", paste0("simulato_dtm_", etichetta_cm(r), ".tif")))
  #coordinates of the center of every pixel
  xy  <- xyFromCell(dtm, seq_len(ncell(dtm)))
  scarto <- values(dtm, mat = FALSE) - terreno(xy[, 1], xy[, 2])
  ok <- !is.na(scarto)
  #bare ground: more than 1 m from the border of every shrub
  nudo <- ok & distanza_arbusti(xy) > 1
  k <- dentro_arbusto(xy)
  sotto_p <- ok & k > 0 & arbusti$tipo[pmax(k, 1)] == "piccolo"
  sotto_g <- ok & k > 0 & arbusti$tipo[pmax(k, 1)] == "grande"
  cat(sprintf("  %5s  suolo nudo: %+.3f (RMSE %.3f) | sotto i piccoli (30 cm): %+.3f, max %+.2f | sotto i grandi (1 m): %+.3f, max %+.2f\n",
              etichetta_cm(r), mean(scarto[nudo]), sqrt(mean(scarto[nudo]^2)),
              mean(scarto[sotto_p]), max(scarto[sotto_p]),
              mean(scarto[sotto_g]), max(scarto[sotto_g])))
}
