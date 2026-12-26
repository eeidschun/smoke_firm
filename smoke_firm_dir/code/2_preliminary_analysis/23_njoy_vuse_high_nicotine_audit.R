# UPC audit for high corrected nicotine concentrations in NJOY and Vuse.
# Sales dates and nominal price per UPC package are from the fixed UPC-month panel; rerun after
# the corrected RMS lineage is rebuilt.
rm(list=ls())
suppressPackageStartupMessages({library(dplyr);library(readr)})
source('smoke_firm_dir/code/fxns/1_paths.R')
stopifnot(SPECS_VERSION=='fixed',file.exists(DEMAND_SPEC_PATH))
spec <- read_csv(DEMAND_SPEC_PATH,
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
load(panel_path('upc'))  # upc_month_t2
sales <- upc_month_t2 %>% filter(units_sum>0) %>%
  group_by(upc12) %>%
  summarise(first_sales_month=min(year_month),last_sales_month=max(year_month),
            active_months=n_distinct(year_month),
            units_sold=sum(units_sum),
            price_per_unit=sum(revenue_nom)/sum(units_sum),
            real_sales=sum(revenue_real),
            nielsen_description={d<-unique(na.omit(descr));
              paste(head(d[nzchar(trimws(d))],3L),collapse=' | ')},
            .groups='drop')
audit <- spec %>%
  filter(brand %in% c('NJOY','VUSE'),exclude==0,nic_mgml>=50) %>%
  select(upc12,brand,type,product_format,nominal_nicotine_pct,nicotine_basis,
         label_nicotine_mgml,nic_mgml,delivered_mgml,total_ml_per_sale,
         nicotine_conversion_status,nicotine_conversion_rule,
         nicotine_source,spec_source,review_note) %>%
  left_join(sales,by='upc12') %>%
  arrange(brand,desc(nic_mgml),upc12)
stopifnot(!anyDuplicated(audit$upc12),nrow(audit)>0)
out <- file.path(PRELIM_DIR,'p_and_n_decomp_t2',
                 'njoy_vuse_upcs_50mgml_plus_audit.csv')
write_csv(audit,out)
cat('Wrote',nrow(audit),'UPCs to',out,'\n')
