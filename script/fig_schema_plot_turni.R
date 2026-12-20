# =============================================================================
# fig_schema_plot_turni.R
# Figura esplicativa del disegno di campionamento ANTENNA 2025:
# una griglia con 4 righe (turni) e 5 colonne (plot). Ogni casella è un plot
# in quel turno: dentro ci sono le 9 pan trap con il numero di api catturate
# e un rettangolo che rappresenta il transetto con il numero di api contate.
#
# ATTENZIONE: la posizione delle 9 trappole nel quadrato è SCHEMATICA
# (stazioni 1-9 in griglia 3 × 3), non quella reale: le coordinate delle
# stazioni non sono ancora arrivate. Anche il transetto è solo un simbolo.
#
# I numeri vengono letti dal file originale di ANTENNA con le stesse regole
# della Tabella plot × data:
#   - individui = somma della colonna Abundance;
#   - righe senza Abundance o senza un turno valido (1-4) non contate.
# =============================================================================

library(readxl)    # legge i file Excel:  https://readxl.tidyverse.org/
library(ggplot2)   # fa i grafici:        https://ggplot2.tidyverse.org/

# --- Percorsi -----------------------------------------------------------------
cartella_tesi <- path.expand("~/tesi")
file_api   <- file.path(cartella_tesi, "dati", "campo",
                        "ANTENNA_2025_api_pantrap_transetti.xlsx")
# la figura contiene dati ANTENNA non pubblicati: va in dati/campo,
# che è escluso da GitHub (resta sul PC e nel backup su Drive)
file_figura <- file.path(cartella_tesi, "dati", "campo",
                         "schema_plot_turni_pantrap_transetti.png")

plot_nomi <- c("Antissa", "Charamida", "Nifida", "Sigri", "Xyta")
turni     <- 1:4

# --- 1. Transetti: individui per plot e turno ----------------------------------
tr <- read_excel(file_api, sheet = "Transects bees", col_types = "text")
tr$ab <- suppressWarnings(as.numeric(tr$Abundance))      # testo -> numero
tr <- tr[tr$Round %in% as.character(turni) & !is.na(tr$ab), ]  # righe contate

# tabella con tutte le 20 combinazioni plot × turno (anche quelle senza righe)
transetti <- expand.grid(plot = plot_nomi, turno = turni,
                         stringsAsFactors = FALSE)
# per ogni combinazione sommo Abundance (0 se il file non ha righe)
transetti$individui <- mapply(function(p, t) {
  sum(tr$ab[tr$Site == p & tr$Round == as.character(t)])
}, transetti$plot, transetti$turno)

# --- 2. Pan trap: individui per plot, turno e stazione -------------------------
pt <- read_excel(file_api, sheet = "Pan Traps bees", col_types = "text")
pt$ab <- suppressWarnings(as.numeric(pt$Abundance))
pt <- pt[pt$Round %in% as.character(turni) & !is.na(pt$ab), ]

# tutte le 180 trappole (5 plot × 4 turni × 9 stazioni), anche quelle a zero
trappole <- expand.grid(plot = plot_nomi, turno = turni, stazione = 1:9,
                        stringsAsFactors = FALSE)
trappole$individui <- mapply(function(p, t, s) {
  sum(pt$ab[pt$Site == p & pt$Round == as.character(t) &
            as.numeric(pt$`Pan Trap Number`) == s])
}, trappole$plot, trappole$turno, trappole$stazione)

# --- 3. Posizione schematica delle trappole nel quadrato -----------------------
# Il quadrato va da 0 a 10. Stazioni 1-3 in alto, 4-6 al centro, 7-9 in basso.
trappole$x <- c(2, 5, 8)[(trappole$stazione - 1) %% 3 + 1]     # colonna
trappole$y <- c(8.6, 6.6, 4.6)[(trappole$stazione - 1) %/% 3 + 1]  # riga
trappole$vuota <- trappole$individui == 0    # per colorare in grigio gli zeri

# Controllo: i totali devono essere quelli della Tabella (248 e 99)
cat("Totale transetti:", sum(transetti$individui), "\n")
cat("Totale pan trap:", sum(trappole$individui), "\n")

# --- 4. Etichette dei turni e dei plot -----------------------------------------
# facet_grid usa questi fattori per righe e colonne, nell'ordine dei livelli
transetti$turno <- factor(paste("Round", transetti$turno))
trappole$turno  <- factor(paste("Round", trappole$turno))

# --- 5. Il grafico --------------------------------------------------------------
# Ogni "strato" (geom_) aggiunge un elemento; facet_grid ripete il disegno
# in una casella per ogni combinazione turno × plot.
# facet_grid: https://ggplot2.tidyverse.org/reference/facet_grid.html
figura <- ggplot() +
  # il quadrato del plot (uguale in tutte le caselle)
  annotate("rect", xmin = 0, xmax = 10, ymin = 0, ymax = 10,
           fill = "grey97", colour = "grey40") +
  # il transetto: rettangolo in basso
  annotate("rect", xmin = 0.6, xmax = 9.4, ymin = 0.7, ymax = 2.7,
           fill = "#fde3b0", colour = "#b8860b") +
  # il numero del transetto dentro il rettangolo
  geom_text(data = transetti,
            aes(x = 5, y = 1.7, label = paste("T", individui)),
            size = 3.6, fontface = "bold", colour = "#7a4f00") +
  # le 9 trappole: cerchi pieni se catturano qualcosa, grigi se vuote
  geom_point(data = trappole,
             aes(x = x, y = y, fill = vuota),
             shape = 21, size = 6.5, colour = "grey30") +
  # il numero di api in ogni trappola
  geom_text(data = trappole, aes(x = x, y = y, label = individui), size = 3) +
  scale_fill_manual(values = c(`FALSE` = "#9ecae1", `TRUE` = "grey85"),
                    guide = "none") +
  facet_grid(turno ~ plot) +          # righe = turni, colonne = plot
  coord_equal(xlim = c(0, 10), ylim = c(0, 10), expand = FALSE) +  # quadrati
  labs(title = "ANTENNA 2025: bees per plot and sampling round",
       subtitle = "Circles: the 9 pan traps (bees per trap, grey = empty). Bar: transect (T = bees counted).",
       caption = "Trap and transect positions are schematic, not the real layout.") +
  theme_void() +                      # niente assi: è uno schema
  theme(strip.text = element_text(face = "bold", size = 10,
                                  margin = margin(3, 3, 3, 3)),
        plot.title = element_text(face = "bold", size = 13),
        plot.background = element_rect(fill = "white", colour = NA),
        plot.margin = margin(10, 10, 10, 10),
        panel.spacing = unit(4, "pt"))

# --- 6. Salvataggio --------------------------------------------------------------
# ggsave: https://ggplot2.tidyverse.org/reference/ggsave.html
dir.create(dirname(file_figura), showWarnings = FALSE)
ggsave(file_figura, figura, width = 10, height = 8.5, dpi = 200)
cat("Figura salvata in:", file_figura, "\n")
