## ============================================================================
## National monthly delivered nicotine concentration (mg/mL), pooled across
## product types -- the nic_mg_per_mL panel of
## national_monthly_series_by_type.png as a single pooled line, built on the
## same subsetting as 2_preliminary_analysis/12_supply_model_nicotine_state.R:
##   - UPC-month panel (upc_month_niccorr_from_full.RData), UNKNOWN brand
##     dropped, units_sum > 0 and mL_sum > 0
##   - distribution-breadth filter: UPC-months with < N_STORES_MIN distinct
##     reporting stores dropped (UPC-months with no store-breadth row are
##     treated as failing, as in 2_preliminary_analysis/12)
## mL-weighted, same definition as 2_preliminary_analysis/1_decompose_t2.R:
##   nic_mg_per_mL = sum(nic_mg) / sum(mL)
##   avg_mL_per_ecig = sum(mL_sq_times_unit_sum) / sum(mL)
##   N_hom = nic_mg_per_mL * avg_mL_per_ecig
##
## Needs input/upc_month_store_breadth.rds from 1_build_data/7.
## Output: output/prelim_analysis/p_and_n_decomp_t2/national_monthly_nicotine.csv with nic_mg_per_mL_national.png,
## nic_hom_national.png, and eliquid_vol_national.png
## ============================================================================
rm(list = ls())
suppressPackageStartupMessages({ library(tidyverse); library(lubridate) })

source("smoke_firm_dir/code/fxns/1_paths.R")
out_dir <- file.path(PRELIM_DIR, "p_and_n_decomp_t2")

N_STORES_MIN <- 3
fxn("5_supply_model_state_fxns.R")  # same annual >7% incumbent rule as analysis 12
## Dated annotations are context, not estimated causal effects. The 2019 JUUL
## marker is November's mint withdrawal; fruit flavors were withdrawn in October.
## FDA/CDC/JUUL sources are retained in the event CSV beside the figure.
figure_events <- tibble::tribble(
  ~num, ~date, ~label, ~source,
  1L, "2018-09-12", "FDA youth-vaping epidemic action and manufacturer letters",
  "https://www.fda.gov/tobacco-products/ctp-newsroom/warning-letters-and-civil-money-penalties-issued-retailers-selling-juul-and-other-e-cigarettes",
  2L, "2018-11-15", "FDA announces flavored-product access plan",
  "https://www.fda.gov/files/newsroom/published/fda-media-steps-to-protect-youth-by-preventing-access-to-flavored-tobacco-products-20181115.pdf",
  3L, "2019-09-01", "EVALI outbreak peaks in September",
  "https://www.cdc.gov/mmwr/volumes/69/wr/mm6903e2.htm",
  4L, "2019-11-07", "JUUL mint withdrawal; fruit withdrawal in October",
  "https://www.juullabs.com/juul-labs-stops-the-sale-of-mint-juulpods-in-the-united-states/",
  5L, "2020-02-06", "FDA flavored-cartridge enforcement begins",
  "https://www.fda.gov/media/135555/download",
  6L, "2020-09-09", "Premarket tobacco application deadline",
  "https://www.fda.gov/tobacco-products/ctp-newsroom/perspective-fdas-progress-tobacco-product-application-review-and-related-enforcement",
  7L, "2022-04-14", "FDA authority extends to synthetic nicotine",
  "https://www.fda.gov/tobacco-products/ctp-newsroom/requirements-products-made-non-tobacco-nicotine-take-effect-april-14",
  8L, "2022-06-23", "FDA issues JUUL marketing denial orders (later stayed)",
  "https://www.fda.gov/tobacco-products/ctp-newsroom/update-fdas-scientific-review-juul-product-applications"
) %>% mutate(date = as.Date(date),
             marker_y = if_else(num %in% c(2L, 4L, 8L), 32.25, 33.25))

## ---- UPC-month panel, same subsetting as 2_preliminary_analysis/12 -------------------------
load(panel_path("upc"))   # upc_month_t2
um_all <- upc_month_t2 %>%
  mutate(brand = str_trim(brand)) %>%
  filter(brand != "UNKNOWN", units_sum > 0, mL_sum > 0) %>%
  group_by(month, brand, upc12) %>%                       # collapse across type rows
  summarise(mL_sum = sum(mL_sum), nic_mg_sum = sum(nic_mg_sum),
            mL_sq_times_unit_sum = sum(mL_sq_times_unit_sum),
            units_sum = sum(units_sum),
            nic_mgml = first(nic_mgml),
            nominal_nicotine_pct = first(nominal_nicotine_pct), .groups = "drop")

breadth_path <- file.path(SUPPORT_DIR, "upc_month_store_breadth.rds")
stopifnot(file.exists(breadth_path))   # run 1_build_data/7 first
breadth <- readRDS(breadth_path)

um <- um_all %>%
  left_join(breadth %>% select(month, upc12, n_stores), by = c("month", "upc12")) %>%
  mutate(n_stores = coalesce(n_stores, 0L)) %>%
  filter(n_stores >= N_STORES_MIN, units_sum > 0)
cat(sprintf("N_STORES_MIN = %d: %d / %d UPC-months kept (%.2f%% of mL retained)\n",
            N_STORES_MIN, nrow(um), nrow(um_all), 100 * sum(um$mL_sum) / sum(um_all$mL_sum)))

## ---- pooled national monthly series and equal-UPC means -----------------------------
natl <- um %>%
  mutate(upc_nic_mg_per_mL = nic_mg_sum / mL_sum,
         upc_mL_per_ecig = mL_sum / units_sum,
         upc_N_hom = upc_nic_mg_per_mL * upc_mL_per_ecig) %>%
  group_by(month) %>%
  # Keep the UPC weights and concentrations available until all means are computed.
  summarise(nic_mgml_unweighted = mean(nic_mgml),
            nic_mgml = weighted.mean(nic_mgml, mL_sum),
            nominal_pct_mL_weighted = weighted.mean(nominal_nicotine_pct, mL_sum),
            nominal_pct_unweighted = mean(nominal_nicotine_pct),
            nic_mg_per_mL = sum(nic_mg_sum) / sum(mL_sum),
            n_active_upcs = n(), mL_sum = sum(mL_sum),
            avg_mL_per_ecig = sum(mL_sq_times_unit_sum) / mL_sum,
            N_hom = nic_mg_per_mL * avg_mL_per_ecig,
            nic_mg_per_mL_unweighted = mean(upc_nic_mg_per_mL),
            avg_mL_per_ecig_unweighted = mean(upc_mL_per_ecig),
            N_hom_unweighted = mean(upc_N_hom),
            .groups = "drop")
# Incumbents are selected by annual mL share among the same filtered UPCs.
roster <- build_share_roster(um %>% mutate(year = year(month)))$roster
incumbent_month <- um %>%
  mutate(year = year(month)) %>%
  semi_join(roster %>% select(year, brand), by = c("year", "brand")) %>%
  group_by(month) %>%
  summarise(nic_mg_per_mL_incumbent_sales_weighted = weighted.mean(nic_mgml, mL_sum),
            nic_mg_per_mL_incumbent_equal_upc = mean(nic_mgml),
            .groups = "drop")
natl <- natl %>% left_join(incumbent_month, by = "month")
stopifnot(!anyNA(natl$nic_mg_per_mL_incumbent_sales_weighted),
          !anyNA(natl$nic_mg_per_mL_incumbent_equal_upc))
write_csv(natl, file.path(out_dir, "national_monthly_nicotine.csv"))

## ---- figure --------------------------------------------------------------------
series_colors <- c("All brands: sales weighted" = "#c0392b",
                   "All brands: equal UPC" = "#2a788e",
                   "Incumbents: sales weighted" = "#7d3c98",
                   "Incumbents: equal UPC" = "#d68910")
plot_national <- function(weighted, unweighted, events, title, y_label,
                          incumbent_weighted = NULL, incumbent_unweighted = NULL) {
  measures <- c(weighted, unweighted, incumbent_weighted, incumbent_unweighted)
  labels <- names(series_colors)[seq_along(measures)]
  lines <- natl %>%
    select(month, all_of(measures)) %>%
    pivot_longer(cols = all_of(measures), names_to = "measure", values_to = "value") %>%
    mutate(measure = factor(labels[match(measure, measures)], levels = labels))
  ggplot(lines, aes(month, value, color = measure)) +
    geom_vline(data = events, aes(xintercept = date),
               linetype = "dashed", color = "grey48", linewidth = 0.35) +
    geom_line(linewidth = 0.9) +
    scale_color_manual(values = series_colors, name = NULL) +
    geom_label(data = events, aes(x = date, y = marker_y, label = num),
               inherit.aes = FALSE, size = 3.2, color = "grey20", fill = "white",
               label.padding = grid::unit(1, "pt"), label.size = 0.2) +
    labs(title = title, x = NULL, y = y_label,
         caption = paste(
           "Equal UPC weight: simple mean across active UPCs in each month.",
           "Incumbents: brands with >7% annual mL share among identified, breadth-filtered UPCs.",
           "Dashed events:  1 Sep 2018 FDA youth-vaping action   2 Nov 2018 FDA flavor-access plan",
           "3 Sep 2019 EVALI peak   4 Nov 2019 JUUL mint withdrawal (fruit in Oct)",
           "5 Feb 2020 flavored-cartridge enforcement   6 Sep 2020 premarket application deadline",
           "7 Apr 2022 synthetic-nicotine authority   8 Jun 2022 JUUL denial orders (later stayed)",
           sep = "\n")) +
    theme_minimal(base_size = 11) +
    theme(panel.grid.minor = element_blank(), axis.text = element_text(size = 14),
          legend.position = "bottom",
          plot.caption = element_text(hjust = 0, size = 10, lineheight = 1.15,
                                      color = "grey35"),
          plot.margin = margin(12, 18, 12, 12))
}
events_above_series <- function(...) {
  series_range <- range(c(...), na.rm = TRUE)
  figure_events %>%
    mutate(marker_y = series_range[2] + diff(series_range) *
             if_else(num %in% c(2L, 4L, 8L), 0.05, 0.10))
}
p <- plot_national("nic_mgml", "nic_mgml_unweighted",
                   events_above_series(natl$nic_mgml, natl$nic_mgml_unweighted,
                                       natl$nic_mg_per_mL_incumbent_sales_weighted,
                                       natl$nic_mg_per_mL_incumbent_equal_upc),
                   "Nicotine Concentration (mg/mL)", "Nicotine Concentration (mg/mL)",
                   "nic_mg_per_mL_incumbent_sales_weighted",
                   "nic_mg_per_mL_incumbent_equal_upc")
p_nhom <- plot_national("N_hom", "N_hom_unweighted",
                        events_above_series(natl$N_hom, natl$N_hom_unweighted),
                        expression("National "*N[hom]),
                        "Delivered nicotine (mg per homogeneous e-cig)")
p_volume <- plot_national("avg_mL_per_ecig", "avg_mL_per_ecig_unweighted",
                          events_above_series(natl$avg_mL_per_ecig, natl$avg_mL_per_ecig_unweighted),
                          "National e-liquid volume per e-cig",
                          "E-liquid volume (mL per e-cig)")
ggsave(file.path(out_dir, "nic_hom_national.png"), p_nhom,
       width = 12, height = 7.6, dpi = 200, bg = "white")
ggsave(file.path(out_dir, "eliquid_vol_national.png"), p_volume,
       width = 12, height = 7.6, dpi = 200, bg = "white")
ggsave(file.path(out_dir, "nic_mg_per_mL_national.png"), p,
       width = 12, height = 7.6, dpi = 200, bg = "white")
write_csv(figure_events %>% select(num, date, label, source),
          file.path(out_dir, "national_monthly_nicotine_events.csv"))

cat("Wrote national_monthly_nicotine.csv and three national figures ->", out_dir, "\n")
