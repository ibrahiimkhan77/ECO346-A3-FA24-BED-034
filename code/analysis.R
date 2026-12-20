# ECO346 Assignment 3 (Section B): remittances maps, projections, change
# This script prints the results and saves the figures.
# Run from the repository root:  Rscript code/analysis.R
# All data are read directly from the course repository.

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(ggplot2)
  library(patchwork)
})

# ---- 0. Settings -------------------------------------------------------------
reg_last3 <- 34L          # <-- CHANGE: last three digits of your registration number
use_colourbar <- TRUE     # TRUE = smooth colour bar legends; FALSE = class legends (use if the colour bar errors)
base_url  <- "https://raw.githubusercontent.com/rafi-amiruddin/DVTE/main/data/"
dir.create("figures", showWarnings = FALSE)

src_note <- "Source: World Bank, World Development Indicators (BX.TRF.PWKR.DT.GD.ZS); Natural Earth 1:110m"
no_data_label <- "No data"

# Equal Earth (EPSG:8857) and Web Mercator (EPSG:3857)
crs_ee <- 8857
crs_wm <- 3857

# ---- 1. Read files straight from the repository --------------------------------
wb_url   <- paste0(base_url, "external/wb_remittances_raw/API_BX.TRF.PWKR.DT.GD.ZS_DS2_en_csv_v2_11345.csv")
meta_url <- paste0(base_url, "external/wb_remittances_raw/Metadata_Country_API_BX.TRF.PWKR.DT.GD.ZS_DS2_en_csv_v2_11345.csv")

# the World Bank file has 4 lines of notes above the column names
raw  <- read_csv(wb_url, skip = 4, show_col_types = FALSE, name_repair = "minimal")
raw  <- raw[, names(raw) != ""]                      # drop the empty column made by trailing commas
meta <- read_csv(meta_url, show_col_types = FALSE, name_repair = "minimal")
meta <- meta[, names(meta) != ""]

countries <- read_csv(paste0(base_url, "countries.csv"), show_col_types = FALSE)
wdi       <- read_csv(paste0(base_url, "wdi_multi.csv"), show_col_types = FALSE)

# read the map straight from the link; fall back to a temporary download only if that fails
map_url <- paste0(base_url, "geo/world_ne110.gpkg")
world <- tryCatch(st_read(paste0("/vsicurl/", map_url), quiet = TRUE), error = function(e) NULL)
if (is.null(world)) {
  map_file <- tempfile(fileext = ".gpkg")
  download.file(map_url, map_file, mode = "wb", quiet = TRUE)
  world <- st_read(map_file, quiet = TRUE)
}

# ---- Q1.1 Reshape, drop aggregates ---------------------------------------------
long <- raw %>%
  pivot_longer(cols = matches("^[0-9]{4}$"), names_to = "year", values_to = "remit") %>%
  mutate(year = as.integer(year)) %>%
  rename(country_name = `Country Name`, code = `Country Code`)

n_rows_long <- nrow(long)
n_codes_raw <- n_distinct(long$code)

joined <- long %>% left_join(meta %>% select(code = `Country Code`, Region, IncomeGroup),
                             by = "code", relationship = "many-to-one")

# join check: every code in the data should find a metadata row
codes_no_meta <- long %>% distinct(code) %>%
  anti_join(meta %>% select(code = `Country Code`), by = "code")
n_no_meta <- nrow(codes_no_meta)
stopifnot(nrow(joined) == n_rows_long)              # join did not duplicate rows

wb <- joined %>% filter(!is.na(Region))             # aggregates have no Region
n_aggregates <- n_codes_raw - n_distinct(wb$code)
n_econ       <- n_distinct(wb$code)
wb_2023      <- wb %>% filter(year == 2023, !is.na(remit))
n_econ_2023  <- nrow(wb_2023)

# ---- Q1.2 Join 2023 to the map on three keys -------------------------------------
v23 <- wb_2023 %>% select(code, remit)
keys <- c("ISO_A3", "ISO_A3_EH", "ADM0_A3")
key_counts <- sapply(keys, function(k) {
  tmp <- world %>% st_drop_geometry() %>%
    left_join(v23, by = setNames("code", k))
  sum(!is.na(tmp$remit))
})
best_key <- names(which.max(key_counts))

# ---- Q1.3 Anti-joins with the best key; recode one unit --------------------------
world_df <- world %>% st_drop_geometry()
anti_map <- world_df %>% filter(!(.data[[best_key]] %in% wb$code))        # map units with no WB row
anti_wb  <- wb %>% distinct(code, country_name) %>%
  filter(!(code %in% world_df[[best_key]]))                               # WB economies with no map unit

# Kosovo: Natural Earth has no ISO code (-99); the World Bank uses XKX
stopifnot("XKX" %in% anti_wb$code, "Kosovo" %in% anti_map$ADMIN)
world[[best_key]] <- ifelse(world$ADMIN == "Kosovo", "XKX", world[[best_key]])

world_v <- world %>% left_join(v23, by = setNames("code", best_key))
n_final <- sum(!is.na(world_v$remit))
world_v_nodata <- world_v %>% st_drop_geometry() %>% filter(is.na(remit))

anti_map2 <- world %>% st_drop_geometry() %>% filter(!(.data[[best_key]] %in% wb$code))
anti_wb2  <- wb %>% distinct(code, country_name) %>% filter(!(code %in% world[[best_key]]))
# map units that match a WB economy but have a missing 2023 value
matched_but_na <- world_v %>% st_drop_geometry() %>%
  filter(is.na(remit), .data[[best_key]] %in% wb$code)

# ---- Q1.4 Focus country --------------------------------------------------------
k <- ((reg_last3 - 1) %% 217) + 1
focus <- countries[k, ]
focus_code <- focus$iso3
focus_name <- focus$country
focus_val  <- wb_2023$remit[wb_2023$code == focus_code]
focus_has_val <- length(focus_val) == 1
focus_on_map  <- focus_code %in% world[[best_key]]
focus_in_wb   <- focus_code %in% wb$code

# ---- helper: map theme and "no data" legend --------------------------------------
map_theme <- theme_void(base_size = 11) +
  theme(plot.title = element_text(face = "bold", size = 11),
        plot.subtitle = element_text(size = 9, colour = "grey30"),
        plot.caption = element_text(size = 7.5, colour = "grey30", hjust = 0),
        legend.position = "bottom", legend.box = "horizontal",
        legend.key.width = unit(if (use_colourbar) 1.6 else 0.9, "cm"), legend.key.height = unit(0.45, "cm"),
        legend.title = element_text(size = 9), legend.text = element_text(size = 8),
        plot.margin = margin(6, 6, 6, 6),
        plot.background = element_rect(fill = "white", colour = NA))

add_nodata <- function(p, nd) {
  p + geom_sf(data = nd, aes(colour = no_data_label), fill = "grey85", linewidth = 0.15,
              inherit.aes = FALSE) +
    scale_colour_manual(name = NULL, values = setNames("grey60", no_data_label)) +
    guides(colour = guide_legend(order = 2, override.aes = list(fill = "grey85", linewidth = 0.4)))
}

# Remittances are very skewed, so the smooth scale uses a square-root transform.
# The class version (use_colourbar <- FALSE) uses six classes and an ordinary legend.
rem_breaks <- c(-Inf, 1, 2.5, 5, 10, 20, Inf)
rem_labels <- c("under 1", "1 to 2.5", "2.5 to 5", "5 to 10", "10 to 20", "20 or more")
add_rem_class <- function(d) {
  d$rem_class <- cut(d$remit, breaks = rem_breaks, labels = rem_labels, right = FALSE)
  d
}
rem_layers <- function(d, lw = 0.1) {
  if (use_colourbar) {
    args <- list(palette = "YlGnBu", direction = 1, breaks = c(0.1, 1, 2.5, 5, 10, 20, 30),
                 labels = function(x) x, name = "Remittances received\n(% of GDP)", na.value = NA,
                 guide = guide_colourbar(order = 1, title.position = "top"))
    # ggplot2 >= 3.5.0 calls the argument 'transform', older versions 'trans'
    args[[if (packageVersion("ggplot2") >= "3.5.0") "transform" else "trans"]] <- "sqrt"
    list(geom_sf(data = d, aes(fill = remit), colour = "white", linewidth = lw),
         do.call(scale_fill_distiller, args))
  } else {
    list(geom_sf(data = add_rem_class(d), aes(fill = rem_class), colour = "white", linewidth = lw),
         scale_fill_brewer(palette = "YlGnBu", direction = 1, drop = FALSE,
                           name = "Remittances received\n(% of GDP)", na.translate = FALSE,
                           guide = guide_legend(order = 1, nrow = 1, title.position = "top")))
  }
}

world_nA <- world_v %>% filter(CONTINENT != "Antarctica")

make_map <- function(sf_obj, proj_label, crs, title_suffix = "") {
  d  <- st_transform(sf_obj, crs)
  nd <- d %>% filter(is.na(remit))
  hd <- d %>% filter(!is.na(remit))
  p <- ggplot() + rem_layers(hd)
  p <- add_nodata(p, nd)
  p + labs(title = paste0("Personal remittances received (% of GDP), 2023", title_suffix, "\nSource: World Bank, World Development Indicators"),
           subtitle = paste0("Projection: ", proj_label, ". Antarctica omitted. Gray = no data."),
           caption = src_note) + map_theme
}

# ---- Q1.5 Equal Earth map -----------------------------------------------------------
p_ee <- make_map(world_nA, "Equal Earth (EPSG:8857)", crs_ee)
ggsave("figures/q1_remittances_2023_equal_earth.svg", p_ee, width = 9, height = 5.6, device = svglite::svglite, bg = "white")

# ---- Q2.1 Continent area shares ------------------------------------------------------
area_share <- function(crs) {
  d <- st_transform(world %>% filter(CONTINENT != "Antarctica"), crs)
  d$area <- as.numeric(st_area(d))
  d %>% st_drop_geometry() %>% group_by(CONTINENT) %>%
    summarise(area = sum(area), .groups = "drop") %>%
    mutate(share = 100 * area / sum(area)) %>% select(CONTINENT, share)
}
shares <- full_join(area_share(crs_wm), area_share(crs_ee), by = "CONTINENT",
                    suffix = c("_wm", "_ee")) %>%
  rename(Continent = CONTINENT, `Web Mercator (%)` = share_wm, `Equal Earth (%)` = share_ee) %>%
  arrange(desc(`Equal Earth (%)`)) %>%
  mutate(across(where(is.numeric), ~ round(.x, 1)))
sh_val <- function(cont, col) shares[[col]][shares$Continent == cont]

# ---- Q2.2 Side-by-side maps ------------------------------------------------------------
p_wm <- make_map(world_nA, "Web Mercator (EPSG:3857)", crs_wm)
p_ee2 <- make_map(world_nA, "Equal Earth (EPSG:8857)", crs_ee)
p_both <- (p_wm + p_ee2) + plot_layout(guides = "collect") &
  theme(legend.position = "bottom")
ggsave("figures/q2_mercator_vs_equal_earth.svg", p_both, width = 14, height = 6, device = svglite::svglite, bg = "white")

# ---- Q3.1 Change 2013 -> 2023 --------------------------------------------------------------
chg <- wb %>% filter(year %in% c(2013, 2023)) %>%
  select(code, country_name, year, remit) %>%
  pivot_wider(names_from = year, values_from = remit, names_prefix = "y") %>%
  filter(!is.na(y2013), !is.na(y2023)) %>%
  mutate(change = y2023 - y2013)

world_c <- world %>% left_join(chg %>% select(code, change), by = setNames("code", best_key))
chg_map <- world_c %>% st_drop_geometry() %>% filter(!is.na(change))
n_chg_map <- nrow(chg_map)
n_fall_map <- sum(chg_map$change < 0)
chg_named <- world_c %>% st_drop_geometry() %>% filter(!is.na(change)) %>%
  select(ADMIN, change, all_of(best_key)) %>%
  left_join(chg %>% select(code, y2013, y2023), by = setNames("code", best_key))
top_rise <- chg_named %>% slice_max(change, n = 1)
top_fall <- chg_named %>% slice_min(change, n = 1)

focus_chg <- chg$change[chg$code == focus_code]
focus_has_chg <- length(focus_chg) == 1

# ---- Q3.2 Diverging map, zero midpoint, equal sides ------------------------------------------
lim <- ceiling(max(abs(chg_map$change)) / 5) * 5      # same distance either side of 0
chg_breaks <- c(-Inf, -10, -5, -1, 1, 5, 10, Inf)         # class version: mirror image around 0
chg_labels <- c("below -10", "-10 to -5", "-5 to -1", "-1 to 1", "1 to 5", "5 to 10", "above 10")
wc <- world_c %>% filter(CONTINENT != "Antarctica") %>% st_transform(crs_ee)
wc_val <- wc %>% filter(!is.na(change))
wc_val$chg_class <- cut(wc_val$change, breaks = chg_breaks, labels = chg_labels, right = FALSE)
if (use_colourbar) {
  p_chg <- ggplot() +
    geom_sf(data = wc_val, aes(fill = change), colour = "white", linewidth = 0.1) +
    scale_fill_gradient2(low = "#b2182b", mid = "#f7f7f7", high = "#2166ac", midpoint = 0,
                         limits = c(-lim, lim), name = "Change in remittances,\n2013 to 2023 (pp of GDP)",
                         guide = guide_colourbar(order = 1, title.position = "top"))
  chg_note <- paste0("Scale is symmetric around 0 (+/-", lim, " pp).")
} else {
  p_chg <- ggplot() +
    geom_sf(data = wc_val, aes(fill = chg_class), colour = "white", linewidth = 0.1) +
    scale_fill_brewer(palette = "RdBu", direction = 1, drop = FALSE, na.translate = FALSE,
                      name = "Change in remittances, 2013 to 2023\n(percentage points of GDP)",
                      guide = guide_legend(order = 1, nrow = 1, title.position = "top"))
  chg_note <- "Classes mirror each other around 0."
}
p_chg <- add_nodata(p_chg, wc %>% filter(is.na(change))) +
  labs(title = "Change in personal remittances received, 2013 to 2023 (percentage points of GDP)\nSource: World Bank, World Development Indicators",
       subtitle = paste("Projection: Equal Earth (EPSG:8857). Antarctica omitted.", chg_note, "Gray = no data."),
       caption = src_note) + map_theme
ggsave("figures/q3_change_2013_2023_equal_earth.svg", p_chg, width = 9, height = 5.6, device = svglite::svglite, bg = "white")

# ---- Bonus numbers: share of map area versus share of population ------------------------------
pop23 <- wdi %>% filter(year == 2023) %>% select(code = iso3, pop)
bd <- world_nA %>% st_transform(crs_ee)
bd$area <- as.numeric(st_area(bd))
bd <- bd %>% st_drop_geometry() %>%
  left_join(pop23, by = setNames("code", best_key))
total_area <- sum(bd$area)
total_pop  <- sum(bd$pop, na.rm = TRUE)
share_of <- function(rows) {
  c(area_pct = round(100 * sum(rows$area) / total_area, 1),
    pop_pct  = round(100 * sum(rows$pop, na.rm = TRUE) / total_pop, 1))
}
cat("\n=== Bonus numbers (percent of map area, percent of population) ===\n")
cat("units with a 2023 population:", sum(!is.na(bd$pop)), "\n")
cat("remittances under 1% of GDP:\n");   print(share_of(bd %>% filter(!is.na(remit), remit < 1)))
cat("remittances 5% of GDP or more:\n"); print(share_of(bd %>% filter(!is.na(remit), remit >= 5)))
no_data_units <- bd %>% filter(is.na(remit))
cat("no remittance data:\n"); print(share_of(no_data_units))
cat("people in units with no data (millions):", round(sum(no_data_units$pop, na.rm = TRUE) / 1e6), "\n")
cat("largest no-data units by population:\n")
print(as.data.frame(no_data_units %>% arrange(desc(pop)) %>% select(ADMIN, pop) %>% head(5)))

# ---- Bonus: Dorling cartogram -----------------------------------------------------------------
bonus_done <- FALSE
if (requireNamespace("cartogram", quietly = TRUE)) {
  pop23 <- wdi %>% filter(year == 2023) %>% select(code = iso3, pop)
  dd <- world_nA %>% st_transform(crs_ee) %>% left_join(pop23, by = setNames("code", best_key)) %>%
    filter(!is.na(pop), pop > 0)
  dor <- cartogram::cartogram_dorling(dd, weight = "pop", k = 5)   # k = circle size; raise it for bigger circles, lower it for smaller ones
  p_dor <- ggplot() + rem_layers(dor %>% filter(!is.na(remit)), lw = 0.2)
  p_dor <- add_nodata(p_dor, dor %>% filter(is.na(remit))) +
    labs(title = "Dorling cartogram: personal remittances received (% of GDP), 2023\nSource: World Bank, World Development Indicators; population: WDI",
         subtitle = "Circle area proportional to 2023 population. Projection: Equal Earth (EPSG:8857) before circle placement. Gray = no data.",
         caption = paste0(src_note, "; population: WDI (wdi_multi.csv)")) + map_theme
  ggsave("figures/bonus_dorling_2023.svg", p_dor, width = 9, height = 5.6, device = svglite::svglite, bg = "white")
  bonus_done <- TRUE
} else message("Package 'cartogram' not installed: install.packages('cartogram') and re-run for the bonus.")

# ---- Print results ----------------------------------------------------------------------------------
cat("\n=== Q1.1 ===\n")
cat("rows in long file:", n_rows_long, "| distinct codes in raw:", n_codes_raw,
    "| codes with no metadata row:", n_no_meta, "| aggregates removed:", n_aggregates, "\n")
cat("economies remaining:", n_econ, "| with a 2023 value:", n_econ_2023, "\n")
cat("\n=== Q1.2 ===\n"); print(key_counts); cat("best key:", best_key, "\n")
cat("\n=== Q1.3 ===\nmap units with no WB row (before recode):\n"); print(as.data.frame(anti_map[, c("ADMIN", keys)]))
cat("WB economies with no map unit (before recode):\n"); print(as.data.frame(anti_wb))
cat("final map units with a value:", n_final, "\n")
cat("map units with no value after recode:", nrow(world_v_nodata), "\n")
cat("  of which matched to a WB economy but NA in 2023:\n"); print(as.data.frame(matched_but_na[, c("ADMIN", best_key)]))
cat("  of which with no WB row at all:\n"); print(as.data.frame(anti_map2[, c("ADMIN", best_key)]))
cat("WB economies still with no map unit:", nrow(anti_wb2), "\n")
cat("\n=== Q1.4 ===\nk =", k, "| focus:", focus_name, focus_code, "| in WB data:", focus_in_wb,
    "| 2023 value:", if (focus_has_val) round(focus_val, 3) else "no value", "| has map unit:", focus_on_map, "\n")
cat("\n=== Q2.1 ===\n"); print(as.data.frame(shares))
cat("\n=== Q3.1 ===\n")
cat("countries on map with a change:", n_chg_map, "| falls:", n_fall_map, "| WB economies with a change:", nrow(chg), "\n")
print(as.data.frame(top_rise)); print(as.data.frame(top_fall))
cat("focus change:", if (focus_has_chg) round(focus_chg, 3) else "no change can be computed", "\n")
cat("legend type:", if (use_colourbar) "colour bar" else "classes", "| symmetric limit: +/-", lim, "\n")
cat("bonus drawn:", bonus_done, "\n")

cat("\n=== Summary counts for your Q1.3 answer ===\n")
cat("map units with no World Bank row:", nrow(anti_map2), "\n")
cat("map units with a row but no 2023 value:", nrow(matched_but_na), "\n")
cat("World Bank economies with no map unit:", nrow(anti_wb2), "\n")
cat("\nDone. Figures saved in figures/.\n")