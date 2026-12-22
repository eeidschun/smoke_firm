## Delivered nicotine concentration across UPCs in their first
## observed month of positive tracked sales, using the corrected panel.
rm(list = ls())
suppressPackageStartupMessages(library(tidyverse))

source("smoke_firm_dir/code/fxns/1_paths.R")
out_dir <- file.path(PRELIM_DIR, "p_and_n_decomp_t2")
load(panel_path("upc"))

## Use the union of brand identities in the nested-logit estimation panel.
demand_brands <- sort(unique(readRDS(
  file.path(if (SPECS_VERSION == "fixed") file.path(SUPPORT_DIR, "upc_master_fixed_specs") else SUPPORT_DIR,
            "demand_instrument_candidates.rds")
)$brand))
stopifnot(length(demand_brands) > 0, !anyNA(demand_brands))
demand_brand_caption <- str_wrap(
  paste0("Demand-roster brands: ", paste(demand_brands, collapse = ", ")), width = 96
)

first_panel_month <- min(upc_month_t2$month)
last_panel_month <- max(upc_month_t2$month)

## Assign entry before screening for measurable concentration so a UPC
## with missing launch-month concentration cannot count as a later entrant.
entries <- upc_month_t2 %>%
  filter(!is.na(upc12), units_sum > 0) %>%
  group_by(upc12) %>%
  filter(month == min(month), month > first_panel_month) %>%
  summarise(
    month = first(month),
    demand_brand = any(str_trim(brand) %in% demand_brands),
    mL = sum(mL_sum),
    nicotine_mg = sum(nic_mg_sum),
    .groups = "drop"
  ) %>%
  mutate(nic_mg_per_mL = nicotine_mg / mL) %>%
  filter(mL > 0, is.finite(nic_mg_per_mL))

monthly_entry_mean <- function(entry_data) {
  entry_data %>%
    group_by(month) %>%
    summarise(nic_mg_per_mL = mean(nic_mg_per_mL), .groups = "drop") %>%
    complete(month = seq(first_panel_month, last_panel_month, by = "month")[-1])
}

panel_caption <- "The first month of the panel is omitted because UPCs already on sale cannot be identified."
demand_entries <- filter(entries, demand_brand)

monthly_percentiles <- function(entry_data) {
  entry_data %>%
    group_by(month) %>%
    summarise(
      p25 = quantile(nic_mg_per_mL, 0.25),
      p50 = median(nic_mg_per_mL),
      p75 = quantile(nic_mg_per_mL, 0.75),
      p90 = quantile(nic_mg_per_mL, 0.90),
      .groups = "drop"
    ) %>%
    complete(month = seq(first_panel_month, last_panel_month, by = "month")[-1])
}

all_percentiles <- monthly_percentiles(entries)
demand_percentiles <- monthly_percentiles(demand_entries)
percentile_limits <- c(0, max(all_percentiles$p90, demand_percentiles$p90, na.rm = TRUE))

plot_percentiles <- function(monthly, title, caption) {
  series <- monthly %>%
    pivot_longer(p25:p90, names_to = "percentile", values_to = "nic_mg_per_mL")

  ggplot(series, aes(month, nic_mg_per_mL, color = percentile)) +
    geom_line(linewidth = 0.7, na.rm = TRUE) +
    geom_point(size = 1.2, na.rm = TRUE) +
    scale_color_manual(
      values = c(p25 = "#6f879b", p50 = "#216782", p75 = "#397d63", p90 = "#b64223"),
      breaks = c("p25", "p50", "p75", "p90"),
      labels = c("25th", "Median", "75th", "90th")
    ) +
    scale_y_continuous(limits = percentile_limits) +
    labs(
      title = title,
      subtitle = "Monthly percentiles at first tracked sale, with equal weight per UPC",
      x = NULL, y = "Delivered nicotine (mg/mL)", color = NULL,
      caption = caption
    ) +
    theme_minimal(base_size = 12) +
    theme(panel.grid.minor = element_blank(), legend.position = "top",
          plot.caption = element_text(hjust = 0))
}

comparison_series <- function(all_upcs, roster_upcs) {
  bind_rows("All UPCs" = all_upcs, "Nine demand-roster brands" = roster_upcs, .id = "sample") %>%
    mutate(sample = factor(sample, levels = c("All UPCs", "Nine demand-roster brands")))
}

mean_comparison <- comparison_series(monthly_entry_mean(entries), monthly_entry_mean(demand_entries))
p_mean_comparison <- ggplot(mean_comparison, aes(month, nic_mg_per_mL, color = sample)) +
  geom_line(linewidth = 0.7, na.rm = TRUE) +
  geom_point(size = 1.3, na.rm = TRUE) +
  scale_color_manual(values = c("#2a788e", "#b64223")) +
  labs(title = "Nicotine concentration of newly observed UPCs",
       subtitle = "Monthly average at first tracked sale, with equal weight per UPC",
       x = NULL, y = "Delivered nicotine (mg/mL)", color = NULL,
       caption = paste(demand_brand_caption, panel_caption, sep = "\n")) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), legend.position = "top",
        plot.caption = element_text(hjust = 0))
ggsave(file.path(out_dir, "nic_mg_per_mL_new_upcs_by_month_comparison.png"),
       p_mean_comparison, width = 12, height = 6, dpi = 200, bg = "white")

p_percentile_comparison <- plot_percentiles(
  comparison_series(all_percentiles, demand_percentiles),
  "Nicotine concentration percentiles of newly observed UPCs",
  paste(demand_brand_caption, panel_caption, sep = "\n")
) +
  facet_wrap(vars(sample), ncol = 1)
ggsave(file.path(out_dir, "nic_mg_per_mL_new_upcs_percentiles_by_month_comparison.png"),
       p_percentile_comparison, width = 12, height = 8, dpi = 200, bg = "white")

