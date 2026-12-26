# Highest nominal-sales UPCs, excluding the current NJOY/Vuse high-nicotine audit.
# Run from the smoke_firm repository root after refreshing that audit.
rm(list=ls())
suppressPackageStartupMessages({library(dplyr); library(readr)})
source('smoke_firm_dir/code/fxns/1_paths.R')
stopifnot(SPECS_VERSION=='fixed', file.exists(DEMAND_SPEC_PATH))
out_dir <- file.path(PRELIM_DIR, 'p_and_n_decomp_t2')
excluded_path <- file.path(out_dir, 'njoy_vuse_upcs_50mgml_plus_audit.csv')
stopifnot(file.exists(excluded_path))
excluded <- read_csv(excluded_path,
  col_types=cols(upc12=col_character(), .default=col_skip()),
  show_col_types=FALSE)$upc12
spec <- read_csv(DEMAND_SPEC_PATH,
  col_types=cols(upc12=col_character(), .default=col_guess()),
  show_col_types=FALSE)
stopifnot(!anyDuplicated(spec$upc12), !anyDuplicated(excluded))
load(panel_path('upc'))  # upc_month_t2
sales <- upc_month_t2 %>%
  filter(!is.na(upc12), units_sum>0) %>%
  group_by(upc12) %>%
  summarise(first_sales_month=min(year_month),
            last_sales_month=max(year_month),
            active_months=n_distinct(year_month),
            units_sold=sum(units_sum),
            price_per_unit=sum(revenue_nom)/sum(units_sum),
            nominal_sales=sum(revenue_nom),
            real_sales=sum(revenue_real),
            nielsen_description={d<-unique(na.omit(descr));
              paste(head(d[nzchar(trimws(d))],3L),collapse=' | ')},
            .groups='drop') %>%
  filter(nominal_sales>0, !(upc12 %in% excluded))
fields <- c('upc12','brand','type','product_format','nominal_nicotine_pct','nicotine_basis',
            'label_nicotine_mgml','nic_mgml','delivered_mgml','total_ml_per_sale',
            'nicotine_conversion_status','nicotine_conversion_rule',
            'nicotine_source','spec_source','review_note')
audit <- sales %>%
  left_join(select(spec, all_of(fields)), by='upc12') %>%
  arrange(desc(nominal_sales), upc12) %>%
  slice_head(n=100L) %>%
  select(all_of(fields), first_sales_month, last_sales_month, active_months,
         units_sold, price_per_unit, nominal_sales, real_sales, nielsen_description)
stopifnot(nrow(audit)==100L, !anyDuplicated(audit$upc12),
          !any(audit$upc12 %in% excluded),
          all(diff(audit$nominal_sales)<=0))
out <- file.path(out_dir, 'top_100_upcs_by_sales_excluding_njoy_vuse_audit.csv')
write_csv(audit, out)
cat('Wrote',nrow(audit),'UPCs to',out,'; unmatched specifications:',
    sum(is.na(audit$brand)),'\n')
