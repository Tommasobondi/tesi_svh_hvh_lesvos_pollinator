#01_dtm_da_nuvole.R: from the point clouds of the ANTENNA 2025 flights to the DTM at 10, 25 and 50 cm
#method of Torresani et al. 2024 (p. 4) -> https://doi.org/10.1038/s41598-023-50308-9, the functions are in 01_funzioni_dtm.R
#only the DTM, DSM and CHM come later (script 03); one DTM for every flight
#needs the clouds (.las or .laz) in dati/drone/nuvole, one file per flight (or one subfolder per flight if it comes in tiles), the file name is the flight name
#gives for every flight: _punti_bassi.laz (lowest points), _dtm_<r>cm.tif, and one table controlli_dtm.csv
#1. parameters: everything that can change is here
#path.expand changes ~ into the home folder (the project folder is ~/tesi)
cartella_tesi <- path.expand("~/tesi")

#source runs the other file: it loads lidR, terra and the functions of the DTM
source(file.path(cartella_tesi, "script/01_funzioni_dtm.R"))

#all in dati/: products of the ANTENNA data, not published, out of git
cartella_nuvole <- file.path(cartella_tesi, "dati/drone/nuvole")
cartella_dtm    <- file.path(cartella_tesi, "dati/drone/dtm")
file_controlli  <- file.path(cartella_dtm, "controlli_dtm.csv")

#pixel side in meters: 10, 25 and 50 cm as Torresani et al. 2024 (p. 4)
risoluzioni <- c(0.10, 0.25, 0.50)

#cell where the lowest point is searched: "the lowest points every 50 cm" (Torresani). Ceola used 0.1 m in her code, but the reference is the paper
passo_suolo <- 0.5

#max memory per chunk (GB), it decides the chunk side (function lato_blocchi); with 16 GB of RAM it leaves room for the rest, if R stops for memory lower it
memoria_gb <- 4

#meters of margin around the chunks of the DTM, so the triangulation near the borders is the same as with all the points
margine_blocco <- 10

#FALSE: if the DTMs of a flight already exist the flight is skipped (useful when new flights arrive), TRUE: do everything again
sovrascrivi <- FALSE

#the temporary files of terra go in risultati/tmp_terra (not in /tmp), so we can see them and delete them
dir.create(file.path(cartella_tesi, "risultati/tmp_terra"), showWarnings = FALSE, recursive = TRUE)
terraOptions(tempdir = file.path(cartella_tesi, "risultati/tmp_terra"))

#2. list of the flights
#creates the output folder if it is not there
dir.create(cartella_dtm, showWarnings = FALSE, recursive = TRUE)

#list of the flights
voli <- elenca_voli(cartella_nuvole)
#no clouds: the drone data are not arrived yet, so stop
if (nrow(voli) == 0)
  stop("Nessuna nuvola (.las o .laz) in ", cartella_nuvole,
       ": i dati da drone non sono ancora arrivati.")
message(nrow(voli), " voli da elaborare: ", paste(voli$volo, collapse = ", "))

#3. loop on the flights
for (i in seq_len(nrow(voli))) {

  #the files that this flight should produce
  dtm_attesi <- file.path(cartella_dtm,
                          paste0(voli$volo[i], "_dtm_", etichetta_cm(risoluzioni), ".tif"))
  #already done: go to the next flight
  if (!sovrascrivi && all(file.exists(dtm_attesi))) {
    message("Volo ", voli$volo[i], ": DTM già fatti, lo salto")
    next
  }

  #all the work of one flight is in this function
  controlli <- dtm_da_nuvola(
    percorso       = voli$percorso[i],
    volo           = voli$volo[i],
    risoluzioni    = risoluzioni,
    passo_suolo    = passo_suolo,
    memoria_gb     = memoria_gb,
    margine_blocco = margine_blocco,
    cartella_dtm   = cartella_dtm
  )

  #update the table after every flight
  salva_controlli(controlli, file_controlli)
  #show the main columns, to see at once if something is strange
  print(controlli[, c("volo", "risoluzione_cm", "n_punti", "n_punti_bassi",
                      "ritorni", "crs_con_quota", "dtm_min", "dtm_max", "minuti")])
}

message("Fatto. Controlli in ", file_controlli)
