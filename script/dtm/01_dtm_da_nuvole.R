#01_dtm_da_nuvole.R: from the point clouds of the ANTENNA 2025 flights to the DTM at 10, 25 and 50 cm
#method of Torresani et al. 2024 
#needs the clouds (.las or .laz) in dati/drone/nuvole, one file per flight (or one subfolder per flight if it comes in tiles), the file name is the flight name, <plot>_t<round>
#one DTM per plot (proposal V14, decided 20 December 2026): made once, from one flight of the plot, and subtracted from the DSM of all four dates (script 03)
#the flight of each plot is the one whose orthomosaic shows the most bare soil, written by hand in volo_dtm (how to measure it is still open)
#gives for every plot: <plot>_punti_bassi.laz (lowest points), <plot>_dtm_<r>cm.tif, and one table controlli_dtm.csv
#1. parameters: everything that can change is here
#path.expand changes ~ into the home folder (the project folder is ~/tesi)
cartella_tesi <- path.expand("~/tesi")

#source runs the other file: it loads lidR, terra and the functions of the DTM
source(file.path(cartella_tesi, "script/dtm/01_funzioni_dtm.R"))

#all in dati/: products of the ANTENNA data, not published, out of git
cartella_nuvole <- file.path(cartella_tesi, "dati/drone/nuvole")
cartella_dtm    <- file.path(cartella_tesi, "dati/drone/dtm")
file_controlli  <- file.path(cartella_dtm, "controlli_dtm.csv")

#pixel side in meters: 10, 25 and 50 cm as Torresani et al. 2024 (p. 4)
risoluzioni <- c(0.10, 0.25, 0.50)

#cell where the lowest point is searched: "the lowest points every 50 cm" (Torresani). Ceola used 0.1 m in her code, but the reference is the paper
passo_suolo <- 0.5

#side of the chunks in meters: the cloud is read 100 x 100 m at a time, a whole plot does not fit in 16 GB of RAM
#not from the paper and it does not change the DTM (the claude_check test gives the same lowest points in chunks and in one block): if R stops for memory lower it (e.g. 50)
lato_blocco <- 100

#meters of margin around the chunks of the DTM, so the triangulation near the borders is the same as with all the points
margine_blocco <- 10

#FALSE: if the DTM of a plot already exists the plot is skipped, TRUE: do everything again
sovrascrivi <- FALSE

#for every plot the flight used for its DTM, written as plot = "flight", for example c(plotA = "plotA_t1")
#the flight with the most bare soil in the orthomosaic, chosen by eye for now; if empty the script stops
volo_dtm <- c()

#the temporary files of terra go in risultati/tmp_terra (not in /tmp), so we can see them and delete them
dir.create(file.path(cartella_tesi, "risultati/tmp_terra"), showWarnings = FALSE, recursive = TRUE)
terraOptions(tempdir = file.path(cartella_tesi, "risultati/tmp_terra"))

#2. list of the flights and flights chosen for the DTM
#creates the output folder if it is not there
dir.create(cartella_dtm, showWarnings = FALSE, recursive = TRUE)

#list of the flights
voli <- elenca_voli(cartella_nuvole)
#no clouds: the drone data are not arrived yet, so stop
if (nrow(voli) == 0)
  stop("Nessuna nuvola (.las o .laz) in ", cartella_nuvole,
       ": i dati da drone non sono ancora arrivati.")
message(nrow(voli), " voli trovati: ", paste(voli$volo, collapse = ", "))

#volo_dtm empty or without the plot names: stop
if (length(volo_dtm) == 0 || is.null(names(volo_dtm)) || any(names(volo_dtm) == ""))
  stop("Scrivere in volo_dtm, per ogni plot, il volo da cui fare il DTM, ",
       "come plot = \"volo\": il volo con più suolo nudo nell'ortomosaico.")

#flights written in volo_dtm but not found: stop (setdiff gives what is in a and not in b)
mancanti <- setdiff(volo_dtm, voli$volo)
if (length(mancanti) > 0)
  stop("Voli scritti in volo_dtm ma non trovati in ", cartella_nuvole, ": ",
       paste(mancanti, collapse = ", "))

#every flight must belong to its plot (plotA = "plotB_t1" is a typo): stop
sbagliati <- volo_dtm[plot_del_volo(volo_dtm) != names(volo_dtm)]
if (length(sbagliati) > 0)
  stop("In volo_dtm ogni volo deve essere del suo plot: ",
       paste(names(sbagliati), "=", sbagliati, collapse = ", "))

#plots with flights but no flight for the DTM: only a message
senza_dtm <- setdiff(unique(plot_del_volo(voli$volo)), names(volo_dtm))
if (length(senza_dtm) > 0)
  message("Plot con voli ma senza volo per il DTM in volo_dtm (per ora li salto): ",
          paste(senza_dtm, collapse = ", "))

#3. loop on the plots: one DTM per plot
for (p in names(volo_dtm)) {

  #the files that this plot should produce
  dtm_attesi <- file.path(cartella_dtm,
                          paste0(p, "_dtm_", etichetta_cm(risoluzioni), ".tif"))
  #already done: go to the next plot
  if (!sovrascrivi && all(file.exists(dtm_attesi))) {
    message("Plot ", p, ": DTM già fatto, lo salto")
    next
  }

  #the flight chosen for this plot
  v <- volo_dtm[[p]]
  #all the work is in this function, the files get the plot name
  controlli <- dtm_da_nuvola(
    percorso       = voli$percorso[voli$volo == v],
    nome           = p,
    risoluzioni    = risoluzioni,
    passo_suolo    = passo_suolo,
    lato_blocco    = lato_blocco,
    margine_blocco = margine_blocco,
    cartella_dtm   = cartella_dtm
  )
  #from which flight the DTM comes
  controlli$volo_dtm <- v

  #update the table after every plot
  salva_controlli(controlli, file_controlli, chiave = "plot")
  #show the main columns, to see at once if something is strange
  print(controlli[, c("plot", "volo_dtm", "risoluzione_cm", "n_punti", "n_punti_bassi",
                      "ritorni", "crs_con_quota", "dtm_min", "dtm_max", "minuti")])
}

message("Fatto. Controlli in ", file_controlli)
