## Annual nicotine and volume trajectories for brands appearing in an annual top five.
rm(list = ls())
suppressPackageStartupMessages({ library(tidyverse); library(lubridate) })
source("smoke_firm_dir/code/fxns/1_paths.R")
out_dir <- file.path(PRELIM_DIR, "p_and_n_decomp_t2")
load(panel_path("upc"))  # upc_month_t2

# Collapse type rows, then compute one annual characteristic per UPC.
upc_year <- upc_month_t2 %>%
  mutate(year = year(month)) %>%
  group_by(year, brand, upc12) %>%
  summarise(mL_sum = sum(mL_sum, na.rm = TRUE),
            nic_mg_sum = sum(nic_mg_sum, na.rm = TRUE),
            mL_sq = sum(mL_sq_times_unit_sum, na.rm = TRUE),
            units_sum = sum(units_sum, na.rm = TRUE),
            nic_mgml = first(nic_mgml),
            nominal_nicotine_pct = first(nominal_nicotine_pct), .groups = "drop") %>%
  filter(brand != "UNKNOWN", mL_sum > 0, units_sum > 0) %>%
  mutate(upc_nic_mg_per_mL = nic_mg_sum / mL_sum,
         upc_mL_per_ecig = mL_sum / units_sum,
         upc_N_hom = upc_nic_mg_per_mL * upc_mL_per_ecig)

brand_year <- upc_year %>%
  group_by(year, brand) %>%
  # Keep the UPC weights and concentrations available until all means are computed.
  summarise(nic_mgml_unweighted = mean(nic_mgml),
            nic_mgml = weighted.mean(nic_mgml, mL_sum),
            nominal_pct_mL_weighted = weighted.mean(nominal_nicotine_pct, mL_sum),
            nominal_pct_unweighted = mean(nominal_nicotine_pct),
            mL_sum = sum(mL_sum), nic_mg_sum = sum(nic_mg_sum),
            mL_sq = sum(mL_sq),
            nic_mg_per_mL = nic_mg_sum / mL_sum,
            avg_mL_per_ecig = mL_sq / mL_sum,
            N_hom = nic_mg_per_mL * avg_mL_per_ecig,
            nic_mg_per_mL_unweighted = mean(upc_nic_mg_per_mL),
            avg_mL_per_ecig_unweighted = mean(upc_mL_per_ecig),
            N_hom_unweighted = mean(upc_N_hom),
            n_upcs = n(), .groups = "drop_last") %>%
  mutate(mL_share = mL_sum / sum(mL_sum)) %>%
  ungroup()

top_brands <- brand_year %>%
  group_by(year) %>% slice_max(mL_sum, n = 5, with_ties = FALSE) %>%
  ungroup() %>% distinct(brand) %>% pull(brand)
brand_order <- brand_year %>%
  filter(brand %in% top_brands) %>% group_by(brand) %>%
  summarise(total_mL = sum(mL_sum), .groups = "drop") %>%
  arrange(desc(total_mL)) %>% pull(brand)
plot_data <- brand_year %>%
  filter(brand %in% top_brands, mL_share >= 0.001) %>%
  complete(brand, year = 2013:2023) %>%
  mutate(brand = factor(brand, levels = brand_order))
write_csv(plot_data, file.path(out_dir, "top_brand_nicotine_by_year.csv"))

series_colors <- c("Sales weighted" = "#c0392b", "Equal UPC weight" = "#2a788e")
plot_brand <- function(weighted, unweighted, title, y_label) {
  lines <- plot_data %>%
    select(year, brand, all_of(c(weighted, unweighted))) %>%
    pivot_longer(cols = all_of(c(weighted, unweighted)),
                 names_to = "measure", values_to = "value") %>%
    mutate(measure = factor(if_else(measure == weighted, "Sales weighted", "Equal UPC weight"),
                            levels = names(series_colors)))
  ggplot(lines, aes(year, value, color = measure, group = measure)) +
    geom_line(linewidth = 0.85, na.rm = TRUE) +
    geom_point(size = 1.5, na.rm = TRUE) +
    facet_wrap(~brand, ncol = 4) +
    scale_x_continuous(breaks = seq(2013, 2023, 2)) +
    scale_color_manual(values = series_colors, name = NULL) +
    expand_limits(y = 0) +
    labs(title = title,
         subtitle = "Annual series for brands in any annual top five.\nShown when national mL share is at least 0.1%.",
         x = NULL, y = y_label,
         caption = "Equal UPC weight: simple mean of annual UPC characteristics within each brand.") +
    theme_minimal(base_size = 12) +
    theme(panel.grid.minor = element_blank(), strip.text = element_text(face = "bold"),
          plot.title.position = "plot", legend.position = "bottom")
}
p_conc <- plot_brand("nic_mgml", "nic_mgml_unweighted",
                     "Nicotine concentration over time, by top brand",
                     "Nicotine concentration (mg/mL)")
p_nhom <- plot_brand("N_hom", "N_hom_unweighted",
                     expression(N[hom]~"over time, by top brand"),
                     expression(N[hom]~"(mg per homogeneous e-cig)"))
p_volume <- plot_brand("avg_mL_per_ecig", "avg_mL_per_ecig_unweighted",
                       "E-liquid volume per e-cig over time, by top brand",
                       "E-liquid volume (mL per e-cig)")
for (item in list(list("nic_mg_per_mL_by_top_brand.png", p_conc),
                  list("nic_hom_by_top_brand.png", p_nhom),
                  list("eliquid_vol_by_top_brand.png", p_volume)))
  ggsave(file.path(out_dir, item[[1]]), item[[2]], width = 13, height = 9.5, dpi = 200, bg = "white")
cat("Top brands:", paste(brand_order, collapse = ", "), "\n")
cat("Wrote top_brand_nicotine_by_year.csv and three top-brand figures\n")
