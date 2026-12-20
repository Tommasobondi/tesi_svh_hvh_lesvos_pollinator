# =====================================================================
# 01_prova_simulata.R
# Prova delle funzioni di 01_funzioni_dtm.R su una nuvola inventata, di cui
# conosciamo il terreno vero. Serve a controllare il CODICE finché non
# arrivano le nuvole vere, non a dire come andrà a Lesbo.
#
# La scena (tutte ipotesi per la prova, non dati):
#   - 120 x 120 m, terreno in pendenza e ondulato;
#   - 60 arbusti piccoli (40 cm di diametro, 30 cm di altezza) e
#     40 grandi (2 m di diametro, 1 m di altezza), a cupola;
#   - 150 punti/m², come una fotogrammetria: solo la superficie vista
#     dall'alto (sotto gli arbusti il suolo non si vede);
#   - rumore delle quote di 1,5 cm (la "vertical resolution" di circa 15 mm
#     in Torresani et al. 2024, p. 4);
#   - ReturnNumber = 0, come in una nuvola senza informazione sui ritorni.
#
# Tre controlli:
#   A. punti bassi a blocchi (50 m) e in un blocco solo: devono essere uguali;
#   B. DTM a blocchi e in un blocco solo: quanto differiscono;
#   C. DTM contro terreno vero: sul suolo nudo e sotto gli arbusti.
# Il blocco unico dà gli stessi numeri della nuvola intera caricata in
# memoria (provato il 18 dicembre 2026), quindi è il riferimento per A e B.
# =====================================================================

cartella_tesi <- path.expand("~/tesi")
source(file.path(cartella_tesi, "script/dtm/01_funzioni_dtm.R"))

set.seed(2026)
# set.seed fissa i numeri casuali: la prova dà sempre lo stesso risultato.

cartella_prova <- file.path(tempdir(), "prova_dtm")
# tempdir() è una cartella temporanea di R, cancellata alla chiusura:
# la prova non lascia file nella tesi.
for (d in c("nuvole", "blocchi", "unico"))
  dir.create(file.path(cartella_prova, d), showWarnings = FALSE, recursive = TRUE)


# ---------------------------------------------------------------------
# 1. La scena inventata
# ---------------------------------------------------------------------

x0 <- 440000; y0 <- 4340000
# Coordinate di partenza in UTM 35N (EPSG:32635), più o meno dove sta Lesbo.
lato <- 120                                    # metri
densita <- 150                                 # punti per m²

terreno <- function(x, y) {
  200 + 0.08 * (x - x0) + 0.03 * (y - y0) +
    1.5 * sin((x - x0) / 15) * cos((y - y0) / 20)
  # quota di 200 m, pendenza dell'8% e del 3%, più ondulazioni di ±1,5 m
}

arbusti <- data.frame(
  x = x0 + runif(100, 5, lato - 5),
  y = y0 + runif(100, 5, lato - 5),
  raggio  = rep(c(0.2, 1.0), times = c(60, 40)),
  altezza = rep(c(0.3, 1.0), times = c(60, 40)),
  tipo    = rep(c("piccolo", "grande"), times = c(60, 40))
)

n <- lato^2 * densita                          # 2.160.000 punti
x <- x0 + runif(n, 0, lato)                    # posizioni a caso, uniformi
y <- y0 + runif(n, 0, lato)
h <- numeric(n)                                # altezza della vegetazione in ogni punto (0 = suolo)
for (k in seq_len(nrow(arbusti))) {
  a <- arbusti[k, ]
  vicini <- which(abs(x - a$x) < a$raggio & abs(y - a$y) < a$raggio)
  # solo i punti nel quadrato attorno all'arbusto: molto più veloce
  d2 <- ((x[vicini] - a$x)^2 + (y[vicini] - a$y)^2) / a$raggio^2
  # distanza dal centro al quadrato, divisa per il raggio al quadrato
  h[vicini] <- pmax(h[vicini], ifelse(d2 < 1, a$altezza * (1 - d2), 0))
  # cupola: altezza piena al centro, zero sul bordo; pmax tiene la più alta
  # dove due arbusti si sovrappongono
}
z <- terreno(x, y) + h + rnorm(n, 0, 0.015)    # superficie vista dall'alto + rumore

las <- senza_avviso_ritorni(LAS(data.frame(X = x, Y = y, Z = z, ReturnNumber = 0L)))
st_crs(las) <- 32635
# Il sistema di riferimento va assegnato così: passato dentro LAS(..., crs = )
# resta nell'oggetto in memoria ma non viene scritto nel file (provato).
senza_avviso_ritorni(writeLAS(las, file.path(cartella_prova, "nuvole", "simulato.laz")))
rm(las, x, y, z, h); invisible(gc())
# writeLAS scrive la nuvola compressa (.laz); poi la togliamo dalla memoria.


# ---------------------------------------------------------------------
# 2. Elaborazione: a blocchi di 50 m e in un blocco solo
# ---------------------------------------------------------------------

voli <- elenca_voli(file.path(cartella_prova, "nuvole"))
stopifnot(nrow(voli) == 1, voli$volo == "simulato")
# stopifnot si ferma con un errore se la condizione è falsa.

esegui <- function(sottocartella, lato_blocco) {
  dtm_da_nuvola(voli$percorso, voli$volo, lato_blocco = lato_blocco,
                cartella_dtm = file.path(cartella_prova, sottocartella))
}
controlli_blocchi <- esegui("blocchi", 50)     # 3 x 3 blocchi da 50 m
controlli_unico   <- esegui("unico", 1000)     # un blocco solo che contiene tutto
print(controlli_blocchi[, c("risoluzione_cm", "n_punti", "n_punti_bassi", "ritorni",
                            "epsg", "pixel_validi", "dtm_min", "dtm_max", "minuti")])


# ---------------------------------------------------------------------
# 3. Controllo A: gli stessi punti bassi?
# ---------------------------------------------------------------------

chiavi <- function(sottocartella) {
  p <- senza_avviso_ritorni(readLAS(file.path(cartella_prova, sottocartella,
                                              "simulato_punti_bassi.laz")))
  sort(paste(p$X, p$Y, p$Z))                   # ogni punto come testo "X Y Z", in ordine
}
kb <- chiavi("blocchi"); ku <- chiavi("unico")
cat(sprintf("\nA. Punti bassi: %d a blocchi, %d in un blocco, identici: %s\n",
            length(kb), length(ku), identical(kb, ku)))


# ---------------------------------------------------------------------
# 4. Controllo B: DTM a blocchi contro blocco unico
# ---------------------------------------------------------------------
# Cause attese di differenza:
#   - a 10 cm, punti che cadono esattamente sul bordo di un pixel: 0,1 non si
#     scrive esatto in binario e il pixel scelto dipende da dove parte la
#     griglia del blocco (a 25 e 50 cm no: 0,25 e 0,5 sono esatti);
#   - sul bordo esterno della nuvola, i triangoli più lunghi della
#     triangolazione unica, che un blocco non vede.
cat("\nB. DTM a blocchi (50 m) contro blocco unico\n")
for (r in c(0.10, 0.25, 0.50)) {
  nome <- paste0("simulato_dtm_", etichetta_cm(r), ".tif")
  a <- rast(file.path(cartella_prova, "blocchi", nome))
  b <- rast(file.path(cartella_prova, "unico", nome))
  stopifnot(compareGeom(a, b))                 # stessa griglia (si ferma se no)
  va <- values(a, mat = FALSE); vb <- values(b, mat = FALSE)
  d  <- abs(va - vb)                           # differenza in metri, pixel per pixel
  na_diversi <- which(is.na(va) != is.na(vb))
  xy <- xyFromCell(a, na_diversi)              # dove stanno i pixel vuoti in uno solo dei due
  dist_bordo <- pmin(xy[, 1] - x0, x0 + lato - xy[, 1], xy[, 2] - y0, y0 + lato - xy[, 2])
  cat(sprintf("  %5s: pixel diversi %.3f%%, massimo %.1f mm; vuoti diversi %d (entro %.1f m dal bordo)\n",
              etichetta_cm(r), 100 * mean(d > 1e-6, na.rm = TRUE),
              1000 * max(d, na.rm = TRUE), length(na_diversi),
              if (length(na_diversi)) max(dist_bordo) else 0))
}


# ---------------------------------------------------------------------
# 5. Controllo C: DTM contro terreno vero
# ---------------------------------------------------------------------

# distanza di ogni pixel dal bordo dell'arbusto più vicino (negativa = dentro)
distanza_arbusti <- function(xy) {
  dmin <- rep(Inf, nrow(xy))
  for (k in seq_len(nrow(arbusti)))
    dmin <- pmin(dmin, sqrt((xy[, 1] - arbusti$x[k])^2 +
                              (xy[, 2] - arbusti$y[k])^2) - arbusti$raggio[k])
  dmin
}
# in quale arbusto cade ogni pixel (0 = nessuno)
dentro_arbusto <- function(xy) {
  quale <- integer(nrow(xy))
  for (k in seq_len(nrow(arbusti)))
    quale[(xy[, 1] - arbusti$x[k])^2 + (xy[, 2] - arbusti$y[k])^2 < arbusti$raggio[k]^2] <- k
  quale
}

cat("\nC. DTM meno terreno vero (metri): media e RMSE; sotto gli arbusti anche il massimo\n")
for (r in c(0.10, 0.25, 0.50)) {
  dtm <- rast(file.path(cartella_prova, "blocchi", paste0("simulato_dtm_", etichetta_cm(r), ".tif")))
  xy  <- xyFromCell(dtm, seq_len(ncell(dtm)))  # coordinate del centro di ogni pixel
  scarto <- values(dtm, mat = FALSE) - terreno(xy[, 1], xy[, 2])
  ok <- !is.na(scarto)
  nudo <- ok & distanza_arbusti(xy) > 1        # suolo a più di 1 m dal bordo di ogni arbusto
  k <- dentro_arbusto(xy)
  sotto_p <- ok & k > 0 & arbusti$tipo[pmax(k, 1)] == "piccolo"
  sotto_g <- ok & k > 0 & arbusti$tipo[pmax(k, 1)] == "grande"
  cat(sprintf("  %5s  suolo nudo: %+.3f (RMSE %.3f) | sotto i piccoli (30 cm): %+.3f, max %+.2f | sotto i grandi (1 m): %+.3f, max %+.2f\n",
              etichetta_cm(r), mean(scarto[nudo]), sqrt(mean(scarto[nudo]^2)),
              mean(scarto[sotto_p]), max(scarto[sotto_p]),
              mean(scarto[sotto_g]), max(scarto[sotto_g])))
}
