#03_funzioni_chm.R: functions for DSM and CHM, as Torresani et al. 2024 (p. 4) -> https://doi.org/10.1038/s41598-023-50308-9
#DSM: rasterize_canopy of lidR with "dsmtin", from all the points of the cloud, at 10, 25 and 50 cm; CHM: "the difference between the DSM and DTM"
#the DTM comes from script 01 (same grid, that starts from 0,0); the common functions (chunks, returns, saving) are in 01_funzioni_dtm.R
#NB negative values of the CHM are not set to zero: it is not in the paper
source(file.path(path.expand("~/tesi"), "script/01_funzioni_dtm.R"))

#DSM and points per pixel of one chunk (from catalog_map)
dsm_blocco <- function(las, risoluzione) {
  #less than 3 points: no triangle possible
  if (npoints(las) < 3) return(NULL)
  las <- prepara_ritorni(las)
  #Torresani et al. 2024 (p. 4): DSM with "dsmtin"; with the default settings it keeps the highest point of every pixel, triangulates and reads the elevation at the center of the pixels
  dsm <- rasterize_canopy(las, res = risoluzione, algorithm = dsmtin())
  #points per m2 in every pixel, same grid (0 = no points: there the DSM comes only from the nearby triangles); it is a check, it does not enter in the CHM -> https://r-lidar.github.io/lidR/reference/rasterize_density.html
  densita <- rasterize_density(las, res = dsm)
  out <- c(dsm, densita)
  names(out) <- c("dsm", "densita")
  out
}

#DSM from the cloud, then CHM = DSM - DTM
#file_dtm = function: resolution -> file of the DTM to subtract (the DTM of the flight, or the single DTM of the plot); the other arguments are as in script 01
#it returns a table of checks, one row per resolution
chm_da_nuvola <- function(percorso, volo, file_dtm,
                          risoluzioni = c(0.10, 0.25, 0.50),
                          memoria_gb = 4, margine_blocco = 10, lato_blocco = NULL,
                          cartella_dsm, cartella_chm) {

  inizio <- Sys.time()
  message("Volo ", volo)
  #the margin is needed so the triangles near the border of the chunk are the same as with the whole cloud
  ctg <- apri_nuvola(percorso, margine = margine_blocco)
  ritorni <- controlla_ritorni(ctg)
  n_punti <- npoints(ctg)
  densita_rett <- n_punti / as.numeric(sf::st_area(ctg))
  controlli <- list()

  for (r in risoluzioni) {
    lato <- if (is.null(lato_blocco))
      lato_blocchi(densita_rett, r, margine_blocco, memoria_gb) else lato_blocco
    suppressMessages(opt_chunk_size(ctg) <- lato)
    message("  DSM a ", etichetta_cm(r), ", blocchi di ", lato, " m")

    #DSM and density of the whole flight, merged from the chunks
    prodotti <- senza_avviso_ritorni(catalog_map(ctg, dsm_blocco, risoluzione = r))

    #the DTM of script 01
    dtm <- rast(file_dtm(r))
    #the part covered by both
    e <- intersect(ext(prodotti), ext(dtm))
    #the two grids start from (0,0) with the same step: cropping on the common part is enough to have the same pixels, no resampling
    prodotti <- crop(prodotti, e); dtm <- crop(dtm, e)
    if (!compareGeom(prodotti, dtm, stopOnError = FALSE))
      stop("DSM e DTM del volo ", volo, " a ", etichetta_cm(r),
           " non hanno la stessa griglia: controllare il file del DTM.")

    #CHM = DSM - DTM (Torresani, p. 4)
    chm <- prodotti[["dsm"]] - dtm
    names(chm) <- "chm"
    #the DSM has "_lidr" in the name, not to confuse it with the one of the lab
    salva_tif(prodotti[["dsm"]],     file.path(cartella_dsm, paste0(volo, "_dsm_lidr_", etichetta_cm(r), ".tif")))
    salva_tif(chm,                   file.path(cartella_chm, paste0(volo, "_chm_", etichetta_cm(r), ".tif")))
    salva_tif(prodotti[["densita"]], file.path(cartella_chm, paste0(volo, "_densita_", etichetta_cm(r), ".tif")))

    v   <- values(chm, mat = FALSE)
    den <- values(prodotti[["densita"]], mat = FALSE)
    ok  <- !is.na(v)
    #no value = no points
    den <- ifelse(is.na(den), 0, den)
    controlli[[length(controlli) + 1]] <- data.frame(
      volo             = volo,
      risoluzione_cm   = r * 100,
      dtm_usato        = basename(file_dtm(r)),
      n_punti          = n_punti,
      densita_punti_m2 = round(mean(den[ok]), 1),
      #pixels without points: there the DSM comes only from the nearby triangles
      perc_pixel_vuoti = round(100 * mean(den[ok] == 0), 2),
      ritorni          = ritorni,
      pixel_validi     = sum(ok),
      chm_min          = min(v[ok]),
      #we look at them, but we do not set them to zero (not in the paper)
      perc_negativi    = round(100 * mean(v[ok] < 0), 2),
      chm_mediana      = median(v[ok]),
      chm_p99          = unname(quantile(v[ok], 0.99)),
      chm_max          = max(v[ok]),
      versione_lidR    = as.character(packageVersion("lidR"))
    )
    rm(prodotti, dtm, chm, v, den, ok); invisible(gc())
  }

  controlli <- do.call(rbind, controlli)
  controlli$minuti <- round(as.numeric(difftime(Sys.time(), inizio, units = "mins")), 1)
  controlli
}
