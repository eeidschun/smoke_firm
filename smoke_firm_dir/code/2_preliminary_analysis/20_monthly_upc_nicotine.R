## National monthly average delivered nicotine across all UPCs with tracked sales.
rm(list = ls())
suppressPackageStartupMessages(library(tidyverse))

source("smoke_firm_dir/code/fxns/1_paths.R")
out_dir <- file.path(PRELIM_DIR, "p_and_n_decomp_t2")
load(file.path(SUPPORT_DIR, "upc_month_niccorr_from_full.RData"))  # upc_month_t2

## Use the union of brand identities in the nested-logit estimation panel.
demand_brands <- sort(unique(readRDS(
  file.path(SUPPORT_DIR, "demand_instrument_candidates.rds")
)$brand))
stopifnot(length(demand_brands) > 0, !anyNA(demand_brands))
demand_brand_caption <- str_wrap(
  paste0("Demand-roster brands: ", paste(demand_brands, collapse = ", ")), width = 96
)

months <- seq(min(upc_month_t2$month), max(upc_month_t2$month), by = "month")
first_month <- min(months)
last_month <- max(months)

sales <- upc_month_t2 %>%
  filter(!is.na(upc12), units_sum > 0) %>%
  group_by(month, upc12) %>%
  summarise(
    mL = sum(mL_sum),
    nicotine_mg = sum(nic_mg_sum),
    demand_brand = any(str_trim(brand) %in% demand_brands),
    .groups = "drop"
  ) %>%
  group_by(upc12) %>%
  mutate(first_sale = min(month), last_sale = max(month)) %>%
  ungroup()

upc_month <- sales %>%
  mutate(nic_mg_per_mL = nicotine_mg / mL) %>%
  filter(mL > 0, is.finite(nic_mg_per_mL))

monthly <- upc_month %>%
  group_by(month) %>%
  summarise(nic_mg_per_mL = mean(nic_mg_per_mL), .groups = "drop") %>%
  complete(month = months)

p <- ggplot(monthly, aes(month, nic_mg_per_mL)) +
  geom_line(color = "#2a788e", linewidth = 0.7, na.rm = TRUE) +
  geom_point(color = "#2a788e", size = 1.5, na.rm = TRUE) +
  labs(
    title = "Nicotine concentration of UPCs sold each month",
    subtitle = "National average, with equal weight per UPC",
    x = NULL, y = "Delivered nicotine (mg/mL)"
  ) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank())

ggsave(file.path(out_dir, "nic_mg_per_mL_by_month_unweighted.png"), p,
       width = 12, height = 6, dpi = 200, bg = "white")

## Last observed sales define exits. Omit the terminal month because subsequent
## activity is unknown, and keep the first month for the exit series.
monthly_exit_mean <- function(upc_month) {
  upc_month %>%
    filter(month == last_sale, month < last_month) %>%
    group_by(month) %>%
    summarise(nic_mg_per_mL = mean(nic_mg_per_mL), .groups = "drop") %>%
    complete(month = months[months < last_month])
}
exit_monthly <- monthly_exit_mean(upc_month)

p_exit <- p %+% exit_monthly +
  labs(title = "Nicotine concentration of exiting UPCs",
       subtitle = "Average at last tracked sale, with equal weight per UPC",
       caption = "The final panel month is omitted because subsequent sales are unobserved.")
ggsave(file.path(out_dir, "nic_mg_per_mL_exiting_upcs_by_month.png"), p_exit,
       width = 12, height = 6, dpi = 200, bg = "white")

monthly_turnover <- function(sales) {
  sales %>%
    group_by(month) %>%
    summarise(
      Entering = sum(month == first_sale),
      Exiting = sum(month == last_sale),
      Continuing = sum(month > first_sale & month < last_sale),
      .groups = "drop"
    ) %>%
    mutate(Entering = replace(Entering, month == first_month, NA_integer_),
           Exiting = replace(Exiting, month == last_month, NA_integer_),
           Continuing = replace(Continuing, month %in% c(first_month, last_month), NA_integer_)) %>%
    pivot_longer(Entering:Continuing, names_to = "status", values_to = "upcs")
}
turnover <- monthly_turnover(sales)

p_turnover <- ggplot(turnover, aes(month, upcs, color = status)) +
  geom_line(linewidth = 0.8, na.rm = TRUE) +
  scale_color_manual(values = c(Entering = "#24768a", Exiting = "#b64223",
                                Continuing = "#47576a")) +
  expand_limits(y = 0) +
  labs(title = "Entering, exiting, and continuing UPCs by month",
       subtitle = "First and last tracked sales define entry and exit",
       x = NULL, y = "UPCs", color = NULL,
       caption = paste("A UPC sold in only one month counts as both entering and exiting.",
                       "Continuing UPCs had sales before and after the month.",
                       "Counts requiring knowledge beyond the panel are omitted at its endpoints.",
                       sep = "\n")) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), legend.position = "top",
        plot.caption = element_text(hjust = 0))
ggsave(file.path(out_dir, "upc_turnover_by_month.png"), p_turnover,
       width = 12, height = 6, dpi = 200, bg = "white")

## Anchor each adjacent-month mean on the UPCs measurable in both months.
## For added UPCs, sum deviations from the current common-set mean and
## divide by the current count. For removed UPCs, subtract deviations
## from the prior common-set mean divided by the prior count.
monthly_decomposition <- function(upc_month) {
  map_dfr(seq_along(months)[-1], function(i) {
    current <- filter(upc_month, month == months[i])
    prior <- filter(upc_month, month == months[i - 1])
    common <- intersect(current$upc12, prior$upc12)
    added <- filter(current, !upc12 %in% common)
    removed <- filter(prior, !upc12 %in% common)
    current_common <- mean(current$nic_mg_per_mL[current$upc12 %in% common])
    prior_common <- mean(prior$nic_mg_per_mL[prior$upc12 %in% common])
    added <- mutate(added, contribution = (nic_mg_per_mL - current_common) / nrow(current))
    removed <- mutate(removed, contribution = (prior_common - nic_mg_per_mL) / nrow(prior))
    tibble(
      month = months[i],
      Entry = sum(added$contribution[added$first_sale == months[i]]),
      Exit = sum(removed$contribution[removed$last_sale == months[i - 1]]),
      `Continuing UPCs` = current_common - prior_common,
      `Gaps and returns` = sum(added$contribution[added$first_sale < months[i]]) +
        sum(removed$contribution[removed$last_sale > months[i - 1]]),
      change = mean(current$nic_mg_per_mL) - mean(prior$nic_mg_per_mL)
    )
  })
}
decomposition <- monthly_decomposition(upc_month)

stopifnot(all(abs(rowSums(select(decomposition, Entry:`Gaps and returns`)) -
                    decomposition$change) < 1e-10))

components <- decomposition %>%
  pivot_longer(Entry:`Gaps and returns`, names_to = "component", values_to = "contribution")
p_decomposition <- ggplot(components, aes(month, contribution, fill = component)) +
  geom_col(width = 26) +
  geom_hline(yintercept = 0, color = "grey65", linewidth = 0.3) +
  geom_line(data = decomposition, aes(month, change), inherit.aes = FALSE,
            color = "grey15", linewidth = 0.55) +
  scale_fill_manual(values = c(Entry = "#24768a", Exit = "#b64223",
                               `Continuing UPCs` = "#688555", `Gaps and returns` = "#a7a4aa"),
                    breaks = c("Entry", "Exit", "Continuing UPCs", "Gaps and returns")) +
  labs(title = "Entry and exit contributions to average nicotine concentration",
       subtitle = "Monthly change in the national UPC-unweighted mean",
       x = NULL, y = "Contribution (mg/mL)", fill = NULL,
       caption = paste("The dark line shows the total change. Exits contribute in the month after last sale.",
                       "Gaps and returns also include changes in whether a UPC has measurable concentration.",
                       sep = "\n")) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), legend.position = "top",
        plot.caption = element_text(hjust = 0))
ggsave(file.path(out_dir, "nic_mg_per_mL_entry_exit_decomp_by_month.png"),
       p_decomposition, width = 12, height = 6, dpi = 200, bg = "white")

band_labels <- c("<10", "10 to <20", "20 to <30", "30+")
band_colors <- setNames(c("#6b859c", "#24768a", "#688555", "#b64223"), band_labels)
nicotine_band <- function(concentration) {
  cut(concentration, breaks = c(-Inf, 10, 20, 30, Inf),
      labels = band_labels, right = FALSE)
}

survival_data <- upc_month %>%
  filter(month == first_sale, month > first_month) %>%
  mutate(
    band = nicotine_band(nic_mg_per_mL),
    duration_months = match(last_sale, months) - match(first_sale, months) + 1L,
    exited = last_sale < last_month
  )
survival_curves <- function(survival_data) {
  km <- survival::survfit(survival::Surv(duration_months, exited) ~ band, data = survival_data)
  tibble(
    duration_months = km$time,
    probability = km$surv,
    band = factor(rep(sub("^band=", "", names(km$strata)), km$strata), levels = band_labels)
  ) %>%
    bind_rows(tibble(duration_months = 0, probability = 1,
                     band = factor(unique(survival_data$band), levels = band_labels))) %>%
    arrange(band, duration_months)
}
km_data <- survival_curves(survival_data)
band_counts <- count(survival_data, band)
survival_labels <- setNames(paste0(band_counts$band, " (n = ", band_counts$n, ")"),
                            band_counts$band)

p_survival <- ggplot(km_data, aes(duration_months, probability, color = band)) +
  geom_step(linewidth = 0.9) +
  scale_color_manual(values = band_colors, labels = survival_labels) +
  scale_y_continuous(labels = scales::label_percent(), limits = c(0, 1)) +
  labs(title = "UPC survival by initial nicotine concentration",
       subtitle = "Kaplan-Meier estimates by concentration at first tracked sale",
       x = "Months since first tracked sale", y = "Estimated survival",
       color = "Initial mg/mL",
       caption = paste("UPCs first observed in the opening month are excluded.",
                       "UPCs sold in the final month are right-censored.")) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), legend.position = "top",
        plot.caption = element_text(hjust = 0))
ggsave(file.path(out_dir, "upc_survival_by_initial_nic_mg_per_mL.png"),
       p_survival, width = 12, height = 6, dpi = 200, bg = "white")

monthly_band_counts <- function(upc_month) {
  upc_month %>%
    count(month, band = nicotine_band(nic_mg_per_mL), name = "upcs") %>%
    complete(month = months, band, fill = list(upcs = 0L))
}
band_counts_monthly <- monthly_band_counts(upc_month)

p_bands <- ggplot(band_counts_monthly, aes(month, upcs, color = band)) +
  geom_line(linewidth = 0.85) +
  scale_color_manual(values = band_colors) +
  expand_limits(y = 0) +
  labs(title = "Active UPCs by nicotine concentration",
       subtitle = "Concentration is measured in the month of tracked sales",
       x = NULL, y = "UPCs", color = "Delivered mg/mL") +
  theme_minimal(base_size = 12) +
  theme(panel.grid.minor = element_blank(), legend.position = "top")
ggsave(file.path(out_dir, "active_upc_counts_by_nic_mg_per_mL_by_month.png"),
       p_bands, width = 12, height = 6, dpi = 200, bg = "white")

demand_monthly <- upc_month %>%
  filter(demand_brand) %>%
  group_by(month) %>%
  summarise(nic_mg_per_mL = mean(nic_mg_per_mL), .groups = "drop") %>%
  complete(month = months)
p_demand <- p %+% demand_monthly +
  labs(title = "Nicotine concentration of UPCs sold by demand-roster brands",
       caption = demand_brand_caption)
ggsave(file.path(out_dir, "nic_mg_per_mL_by_month_unweighted_incumbents.png"),
       p_demand, width = 12, height = 6, dpi = 200, bg = "white")



comparison_series <- function(all_upcs, roster_upcs) {
  bind_rows("All UPCs" = all_upcs, "Nine demand-roster brands" = roster_upcs, .id = "sample") %>%
    mutate(sample = factor(sample, levels = c("All UPCs", "Nine demand-roster brands")))
}

compare_means <- function(template, all_upcs, roster_upcs, caption) {
  template %+% comparison_series(all_upcs, roster_upcs) +
    aes(color = sample) +
    # Replace the fixed-color layers with layers mapped to sample.
    labs(color = NULL, caption = caption)
}
# Keep the axis and labels from the standalone figures, but map line colors
# and points to the sample in each comparison.
p_active_comparison <- compare_means(p, monthly, demand_monthly, demand_brand_caption)
p_active_comparison$layers <- list()
p_active_comparison <- p_active_comparison +
  geom_line(linewidth = 0.7, na.rm = TRUE) +
  geom_point(size = 1.3, na.rm = TRUE) +
  scale_color_manual(values = c("#2a788e", "#b64223")) +
  theme(legend.position = "top", plot.caption = element_text(hjust = 0))

roster_upc_month <- filter(upc_month, demand_brand)
p_exit_comparison <- p_active_comparison %+%
  comparison_series(exit_monthly, monthly_exit_mean(roster_upc_month)) +
  labs(title = "Nicotine concentration of exiting UPCs",
       subtitle = "Monthly average at last tracked sale, with equal weight per UPC",
       caption = paste(demand_brand_caption, p_exit$labels$caption, sep = "\n"))

p_turnover_comparison <- p_turnover %+%
  comparison_series(turnover, monthly_turnover(filter(sales, demand_brand))) +
  facet_wrap(vars(sample), ncol = 1) +
  labs(caption = paste(demand_brand_caption, p_turnover$labels$caption, sep = "\n"))

roster_decomp <- monthly_decomposition(roster_upc_month)
stopifnot(all(abs(rowSums(select(roster_decomp, Entry:`Gaps and returns`)) -
                    roster_decomp$change) < 1e-10))
combined_decomp <- comparison_series(decomposition, roster_decomp)
combined_components <- combined_decomp %>%
  pivot_longer(Entry:`Gaps and returns`, names_to = "component", values_to = "contribution")
p_decomp_comparison <- p_decomposition %+% combined_components
p_decomp_comparison$layers <- p_decomp_comparison$layers[1:2]
p_decomp_comparison <- p_decomp_comparison +
  geom_line(data = combined_decomp, aes(month, change), inherit.aes = FALSE,
            color = "grey15", linewidth = 0.55) +
  facet_wrap(vars(sample), ncol = 1) +
  labs(caption = paste(demand_brand_caption, p_decomposition$labels$caption, sep = "\n"))

roster_survival <- survival_curves(filter(survival_data, demand_brand))
p_survival_comparison <- p_survival %+% comparison_series(km_data, roster_survival) +
  facet_wrap(vars(sample), ncol = 1) +
  labs(caption = paste(demand_brand_caption, p_survival$labels$caption, sep = "\n"))
p_survival_comparison <- suppressMessages(
  p_survival_comparison + scale_color_manual(values = band_colors)
)

p_bands_comparison <- p_bands %+%
  comparison_series(band_counts_monthly, monthly_band_counts(roster_upc_month)) +
  facet_wrap(vars(sample), ncol = 1) +
  labs(caption = demand_brand_caption)

comparison_plots <- list(
  nic_mg_per_mL_by_month_unweighted_comparison = p_active_comparison,
  nic_mg_per_mL_exiting_upcs_by_month_comparison = p_exit_comparison,
  upc_turnover_by_month_comparison = p_turnover_comparison,
  nic_mg_per_mL_entry_exit_decomp_by_month_comparison = p_decomp_comparison,
  upc_survival_by_initial_nic_mg_per_mL_comparison = p_survival_comparison,
  active_upc_counts_by_nic_mg_per_mL_by_month_comparison = p_bands_comparison
)
iwalk(comparison_plots, function(plot, name) {
  height <- if (name %in% names(comparison_plots)[1:2]) 6 else 8
  ggsave(file.path(out_dir, paste0(name, ".png")), plot,
         width = 12, height = height, dpi = 200, bg = "white")
})

