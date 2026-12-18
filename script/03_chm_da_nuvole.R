#03_chm_da_nuvole.R: DSM from the point clouds and CHM = DSM - DTM at 10, 25 and 50 cm, as Torresani et al. 2024 (p. 4) -> https://doi.org/10.1038/s41598-023-50308-9
#the DTM comes from script 01, the functions are in 03_funzioni_chm.R
#single DTM per plot (proposal V14): if for a plot we choose the date with less vegetation, we write it in dtm_unico and all the dates of the plot subtract that DTM; if dtm_unico is empty every flight uses its own DTM
#gives for every flight and resolution: dati/drone/dsm/<flight>_dsm_lidr_<r>cm.tif (DSM), risultati/chm/<flight>_chm_<r>cm.tif (CHM), risultati/chm/<flight>_densita_<r>cm.tif (points per m2 in every pixel) and risultati/chm/controlli_chm.csv
cartella_tesi <- path.expand("~/tesi")
#it loads also 01_funzioni_dtm.R (lidR, terra and the common functions)
source(file.path(cartella_tesi, "script/03_funzioni_chm.R"))

#1. parameters
cartella_nuvole <- file.path(cartella_tesi, "dati/drone/nuvole")
cartella_dtm    <- file.path(cartella_tesi, "dati/drone/dtm")
cartella_dsm    <- file.path(cartella_tesi, "dati/drone/dsm")
cartella_chm    <- file.path(cartella_tesi, "risultati/chm")
file_controlli  <- file.path(cartella_chm, "controlli_chm.csv")

#resolutions as Torresani et al. 2024 (p. 4), max memory per chunk (see script 01), meters of margin around the chunks, FALSE = skip the flights already done
risoluzioni    <- c(0.10, 0.25, 0.50)
memoria_gb     <- 4
margine_blocco <- 10
sovrascrivi    <- FALSE

#empty: every flight subtracts its own DTM. For a single DTM per plot write plot = flight to take the DTM from, for example c(Chita = "Chita_t1")
#the plot of a flight is the name of the flight without the final "_t<turn>"
dtm_unico <- c()

dir.create(file.path(cartella_tesi, "risultati/tmp_terra"), showWarnings = FALSE, recursive = TRUE)
terraOptions(tempdir = file.path(cartella_tesi, "risultati/tmp_terra"))

#2. which DTM for every flight
#it returns a function: given the resolution, it gives the file of the DTM
dtm_del_volo <- function(volo) {
  #"Chita_t3" -> "Chita"
  plot <- sub("_t[0-9]+$", "", volo)
  sorgente <- if (plot %in% names(dtm_unico)) dtm_unico[[plot]] else volo
  function(r) file.path(cartella_dtm, paste0(sorgente, "_dtm_", etichetta_cm(r), ".tif"))
}

#3. loop on the flights
for (d in c(cartella_dsm, cartella_chm)) dir.create(d, showWarnings = FALSE, recursive = TRUE)

voli <- elenca_voli(cartella_nuvole)
#no clouds: the drone data are not arrived yet, so stop
if (nrow(voli) == 0)
  stop("Nessuna nuvola (.las o .laz) in ", cartella_nuvole,
       ": i dati da drone non sono ancora arrivati.")

for (i in seq_len(nrow(voli))) {
  volo <- voli$volo[i]
  file_dtm <- dtm_del_volo(volo)
  #if the DTM is missing: warning and next flight (script 01 first)
  mancano <- !file.exists(file_dtm(risoluzioni))
  if (any(mancano)) {
    warning("Volo ", volo, ": manca il DTM (", paste(basename(file_dtm(risoluzioni))[mancano], collapse = ", "),
            "). Prima lo script 01.")
    next
  }
  #skip the flights already done
  chm_attesi <- file.path(cartella_chm, paste0(volo, "_chm_", etichetta_cm(risoluzioni), ".tif"))
  if (!sovrascrivi && all(file.exists(chm_attesi))) {
    message("Volo ", volo, ": CHM già fatti, lo salto")
    next
  }
  controlli <- chm_da_nuvola(voli$percorso[i], volo, file_dtm,
                             risoluzioni = risoluzioni, memoria_gb = memoria_gb,
                             margine_blocco = margine_blocco,
                             cartella_dsm = cartella_dsm, cartella_chm = cartella_chm)
  salva_controlli(controlli, file_controlli)
  print(controlli[, c("volo", "risoluzione_cm", "dtm_usato", "perc_pixel_vuoti",
                      "perc_negativi", "chm_mediana", "chm_p99", "minuti")])
}

message("Fatto. Controlli in ", file_controlli)
