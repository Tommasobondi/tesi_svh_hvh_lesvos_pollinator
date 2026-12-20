#01_funzioni_dtm.R: functions to build the DTM (terrain model) from a drone point cloud
#method of Torresani et al. 2024 (p. 4): lowest points every 50 cm, then rasterize_canopy with dsmtin -> https://doi.org/10.1038/s41598-023-50308-9
#only the DTM here, DSM and CHM (DSM - DTM) come later, in script 03
#one DTM per plot, from one flight, valid for all the dates of the plot (proposal V14, decided 20 December 2026)
#lidR is the package for point clouds -> https://r-lidar.github.io/lidRbook/
library(lidR)
#terra is for rasters -> https://rspatial.github.io/terra/
library(terra)

#no progress bars from lidR, they fill the screen
options(lidR.progress = FALSE)

#from 0.1 (meters) to "10cm", used in the file names
etichetta_cm <- function(risoluzione) {
  #sprintf("%g") writes the number without useless zeros
  paste0(sprintf("%g", risoluzione * 100), "cm")
}

#each .las/.laz file is a flight, the file name is the flight name
#if a flight comes in tiles, put the tiles in a subfolder: the subfolder is one flight
elenca_voli <- function(cartella) {
  #list.files, the pattern keeps only the files that end with .las or .laz
  file <- list.files(cartella, pattern = "\\.la[sz]$", ignore.case = TRUE,
                     full.names = TRUE)
  #list.dirs lists the subfolders (recursive = FALSE: first level only)
  sottocartelle <- list.dirs(cartella, recursive = FALSE)
  #vapply gives TRUE if a subfolder contains at least one .las or .laz
  con_nuvole <- vapply(sottocartelle, function(d)
    length(list.files(d, pattern = "\\.la[sz]$", ignore.case = TRUE)) > 0,
    logical(1))
  #basename keeps only the name, sub takes away the extension
  voli <- data.frame(
    volo     = c(sub("\\.la[sz]$", "", basename(file), ignore.case = TRUE),
                 basename(sottocartelle[con_nuvole])),
    percorso = c(file, sottocartelle[con_nuvole])
  )
  #two flights with the same name would overwrite their files, so stop
  if (anyDuplicated(voli$volo))
    stop("Due voli con lo stesso nome: ",
         paste(voli$volo[duplicated(voli$volo)], collapse = ", "))
  voli
}

#from the flight name to the plot name: flights are <plot>_t<round>, "plotA_t3" -> "plotA"
plot_del_volo <- function(volo) {
  sub("_t[0-9]+$", "", volo)
}

#dsmtin uses ONLY the points with ReturnNumber = 1 (first returns), see the function pitfree in lidR 4.3.4
#a photogrammetric cloud has no returns: Metashape can write 1 (fine) or 0 (dsmtin would stop with "No first returns found")
#all 0 -> we set all to 1, so every point counts as surface; mixed values -> we stop
prepara_ritorni <- function(las) {
  r <- las$ReturnNumber
  if (all(r == 1L)) return(las)
  if (all(r == 0L)) {
    las$ReturnNumber <- rep(1L, length(r))
    return(las)
  }
  #mixed values are not normal for photogrammetry, dsmtin would drop points without telling
  stop("ReturnNumber con valori misti (", paste(sort(unique(r)), collapse = ", "),
       "): non è una nuvola da fotogrammetria come ci aspettiamo. ",
       "Controllare con il laboratorio prima di andare avanti.")
}

#lidR warns at every chunk when ReturnNumber is 0, we already know it (prepara_ritorni)
#withCallingHandlers -> https://stat.ethz.ch/R-manual/R-devel/library/base/html/conditions.html
#NB only those warnings are muffled, all the others stay visible
senza_avviso_ritorni <- function(espressione) {
  withCallingHandlers(espressione, warning = function(w) {
    if (grepl("return number equal to 0|number of returns", conditionMessage(w)))
      invokeRestart("muffleWarning")
  })
}

#reads 1 point every 1000 of the first file, to see if ReturnNumber is all 1, all 0 or mixed
controlla_ritorni <- function(ctg) {
  #select = "r" reads only the return number (X, Y, Z are always read), -keep_every_nth is a LAStools filter
  campione <- senza_avviso_ritorni(
    readLAS(ctg$filename[1], select = "r", filter = "-keep_every_nth 1000"))
  r <- campione$ReturnNumber
  if (all(r == 1L)) return("tutti 1")
  if (all(r == 0L)) return("tutti 0, messi a 1")
  stop("ReturnNumber con valori misti nel file ", basename(ctg$filename[1]),
       ": controllare con il laboratorio.")
}

#readLAScatalog reads only the headers of the files, the points are read later, one chunk at a time
#the spatial index (.lax) lets lidR jump to the points of a chunk, it does not change the points -> https://r-lidar.github.io/lidRbook/engine.html
apri_nuvola <- function(percorso, margine) {
  ctg <- readLAScatalog(percorso)
  #without crs we do not know where the points are or the units of Z, so we stop (ask the lab)
  if (is.na(sf::st_crs(ctg)))
    stop("La nuvola ", percorso, " non ha un sistema di riferimento: ",
         "chiederlo al laboratorio, non lo indoviniamo.")
  for (f in ctg$filename) {
    #name of the index file
    lax <- sub("\\.la[sz]$", ".lax", f, ignore.case = TRUE)
    if (!file.exists(lax)) {
      message("  creo l'indice spaziale di ", basename(f))
      #writes the .lax index -> https://rdrr.io/cran/rlas/man/writelax.html
      rlas::writelax(f)
    }
  }
  #open it again, so lidR sees the indexes
  ctg <- readLAScatalog(percorso)
  #options of the catalog: no progress graph, read only X, Y, Z and ReturnNumber (xyzr) to save memory,
  #margin around every chunk, chunks on multiples of the side starting from 0 (so the grids of 10, 25 and 50 cm fit)
  opt_progress(ctg)        <- FALSE
  opt_select(ctg)          <- "xyzr"
  opt_chunk_buffer(ctg)    <- margine
  opt_chunk_alignment(ctg) <- c(0, 0)
  ctg
}

#how big every chunk must be, so the memory does not finish
#measured on this PC with lidR 4.3.4 (18 December 2026, tests from 6 to 24 million points, triangulation included):
#a chunk uses about 65 bytes per point plus 410 bytes per pixel (margin included)
#the side is the biggest that fits in memoria_gb, rounded down to multiples of 10 m, between 20 and 600 m
lato_blocchi <- function(densita, risoluzione, margine, memoria_gb) {
  #memory per m2 of chunk
  byte_per_m2 <- 65 * densita + 410 / risoluzione^2
  lato_con_margine <- sqrt(memoria_gb * 1e9 / byte_per_m2)
  lato <- floor((lato_con_margine - 2 * margine) / 10) * 10
  min(max(lato, 20), 600)
}

#functions applied to every chunk by catalog_map -> https://r-lidar.github.io/lidR/reference/catalog_map.html
#catalog_map reads a chunk with its margin, applies the function, cuts the margin from the result and at the end merges the pieces
punti_bassi_blocco <- function(las, passo) {
  #chunk without points: nothing to return
  if (is.empty(las)) return(NULL)
  las <- prepara_ritorni(las)
  #Torresani et al. 2024 (p. 4): "selecting the lowest points every 50 cm"
  #lowest(0.5) splits the plane in cells of 50 x 50 cm (starting from 0,0) and keeps the lowest point of every cell -> https://r-lidar.github.io/lidR/reference/decimate_points.html
  #with 1 m of margin the cells on the border of the chunk see all their points: same points as the whole cloud (test of 18 December 2026)
  decimate_points(las, lowest(passo))
}

#DTM of one chunk, from the lowest points only
dtm_blocco <- function(las, risoluzione) {
  #less than 3 points: no triangle possible
  if (npoints(las) < 3) return(NULL)
  #same function of the DSM, rasterize_canopy with dsmtin (Torresani et al. 2024, p. 4), but on the lowest points only -> https://r-lidar.github.io/lidR/reference/rasterize_canopy.html
  #dsmtin joins the points in triangles (Delaunay) and reads the elevation at the center of every pixel
  #the grid starts from (0,0) with step = resolution: the DSM of script 03 falls on the same pixels, no resampling
  rasterize_canopy(las, res = risoluzione, algorithm = dsmtin())
}

#save a raster as compressed GeoTIFF
salva_tif <- function(r, file) {
  #FLT4S = decimals at 32 bit, DEFLATE compresses without loss, PREDICTOR=3 helps with decimals, TILED writes in tiles (faster to read in pieces)
  #https://rspatial.github.io/terra/reference/writeRaster.html
  writeRaster(r, file, overwrite = TRUE, datatype = "FLT4S",
              gdal = c("COMPRESS=DEFLATE", "PREDICTOR=3", "TILED=YES"))
}

#from one flight to the DTM at three resolutions
#percorso = a .las/.laz file or a folder of tiles (the flight chosen for the plot), nome = name used in the files (the plot, one DTM per plot), risoluzioni = pixel side in meters (Torresani: 0.10, 0.25, 0.50),
#passo_suolo = side of the cell of the lowest point (Torresani: 0.5 m), memoria_gb = max memory per chunk, margine_blocco = margin around the chunks of the DTM (m),
#lato_blocco = if given, use this chunk side instead of computing it, cartella_dtm = where to save lowest points and DTM
#it returns a table of checks, one row per resolution
dtm_da_nuvola <- function(percorso, nome,
                          risoluzioni = c(0.10, 0.25, 0.50),
                          passo_suolo = 0.5,
                          memoria_gb = 4,
                          margine_blocco = 10,
                          lato_blocco = NULL,
                          cartella_dtm) {

  #to know how long it takes
  inizio <- Sys.time()
  message("DTM di ", nome)

  #step 1: lowest points every 50 cm, reading the cloud only once
  ctg <- apri_nuvola(percorso, margine = 1)
  #"tutti 1" or "tutti 0, messi a 1"
  ritorni <- controlla_ritorni(ctg)
  n_punti <- npoints(ctg)
  #points per m2 on the rectangle that contains the files, used for the chunk side
  densita <- n_punti / as.numeric(sf::st_area(ctg))
  lato <- if (is.null(lato_blocco)) lato_blocchi(densita, passo_suolo, 1, memoria_gb) else lato_blocco
  #suppressMessages hides the lidR tip "chunk size smaller than 250 is likely to be irrelevant": here small chunks are needed for the memory
  suppressMessages(opt_chunk_size(ctg) <- lato)
  message("  ", format(n_punti, big.mark = " "), " punti, ritorni: ", ritorni,
          "; punti bassi a blocchi di ", lato, " m")

  #lowest points of the whole flight, merged from the chunks
  punti_bassi <- senza_avviso_ritorni(
    catalog_map(ctg, punti_bassi_blocco, passo = passo_suolo))
  n_bassi <- npoints(punti_bassi)
  file_bassi <- file.path(cartella_dtm, paste0(nome, "_punti_bassi.laz"))
  #we save the lowest points: they are the DTM before the triangulation, look at them in CloudCompare or QGIS to see where the DTM climbs on vegetation or rocks
  senza_avviso_ritorni(writeLAS(punti_bassi, file_bassi))
  #free the memory
  rm(punti_bassi); invisible(gc())

  #step 2: DTM at every resolution, from the lowest points only
  #margin of 10 m, so the triangles near the border of the chunk are the same as with all the points together
  ctg_bassi <- apri_nuvola(file_bassi, margine = margine_blocco)
  densita_bassi <- n_bassi / as.numeric(sf::st_area(ctg_bassi))
  controlli <- list()

  for (r in risoluzioni) {
    lato_r <- if (is.null(lato_blocco))
      lato_blocchi(densita_bassi, r, margine_blocco, memoria_gb) else lato_blocco
    suppressMessages(opt_chunk_size(ctg_bassi) <- lato_r)
    message("  DTM a ", etichetta_cm(r), ", blocchi di ", lato_r, " m")

    #dtm_blocco on every chunk, then merge
    dtm <- senza_avviso_ritorni(catalog_map(ctg_bassi, dtm_blocco, risoluzione = r))
    names(dtm) <- "dtm"
    salva_tif(dtm, file.path(cartella_dtm, paste0(nome, "_dtm_", etichetta_cm(r), ".tif")))

    #all the elevations of the DTM in a vector, only the pixels with a value
    v <- values(dtm, mat = FALSE)
    v <- v[!is.na(v)]
    controlli[[length(controlli) + 1]] <- data.frame(
      plot           = nome,
      risoluzione_cm = r * 100,
      n_punti        = n_punti,
      n_punti_bassi  = n_bassi,
      ritorni        = ritorni,
      crs            = sf::st_crs(ctg)$Name,
      epsg           = sf::st_crs(ctg)$epsg,
      #TRUE if the file declares also the vertical reference (question V5)
      crs_con_quota  = grepl("VERTCRS|VERT_CS", sf::st_crs(ctg)$wkt),
      pixel_validi   = length(v),
      dtm_min        = min(v),
      dtm_mediana    = median(v),
      dtm_max        = max(v),
      versione_lidR  = as.character(packageVersion("lidR"))
    )
    #free the memory before the next resolution
    rm(dtm, v); invisible(gc())
  }

  #one table, one row per resolution
  controlli <- do.call(rbind, controlli)
  controlli$minuti <- round(as.numeric(difftime(Sys.time(), inizio, units = "mins")), 1)
  controlli
}

#add the rows of a plot or of a flight to the table of checks; chiave = the column that says whose rows they are ("plot" for the DTM, "volo" for the CHM)
#if they are already there (script run again) the old rows are replaced
salva_controlli <- function(controlli, file, chiave = "volo") {
  if (file.exists(file)) {
    vecchia <- read.csv(file)
    vecchia <- vecchia[!vecchia[[chiave]] %in% controlli[[chiave]], , drop = FALSE]
    controlli <- rbind(vecchia[, names(controlli)], controlli)
  }
  write.csv(controlli, file, row.names = FALSE)
}
