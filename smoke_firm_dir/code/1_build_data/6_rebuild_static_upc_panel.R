# Rebuild UPC-month and brand-month panels using one fixed spec per UPC.
# Run from smoke_firm repository root. The source panel is retained separately.
suppressPackageStartupMessages({library(dplyr);library(readr)})
source('smoke_firm_dir/code/fxns/1_paths.R')
e <- new.env(parent=emptyenv())
load(if (SPECS_VERSION == 'fixed') file.path(SUPPORT_DIR, 'upc_master_fixed_specs', 'raw_upc_month_t2.RData') else file.path(SUPPORT_DIR,'upc_month_niccorr_from_full.RData'),envir=e)
old <- e$upc_month_t2
spec_path <- file.path(SUPPORT_DIR,'upc_master_fixed_specs','static_upc_specifications_1483.csv')
spec <- read_csv(spec_path,
                 col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
# Reviewed rows on the raw UPC specs sheet override the generated table.
review_path <- file.path(FIRM_DIR,'raw','manual_upc_specs','upc_specifications.xlsx')
review <- openxlsx::read.xlsx(review_path,sheet='UPC specs')
verified <- review[!is.na(review$review_date) & nzchar(as.character(review$review_date)),,drop=FALSE]
stopifnot(nrow(verified)>0)
verified$upc12 <- sprintf('%012.0f',as.numeric(verified$upc12))
verified$type <- as.character(verified$t2_type)
verified$num_cartridges <- as.numeric(verified$liquid_units)
verified$total_ml_per_sale <- as.numeric(verified$total_ml)
verified$ml_per_cartridge <- as.numeric(verified$ml_per_liquid_unit)
verified$exclude <- as.integer(as.character(verified$hardware_only) %in% c("TRUE", "1"))
verified$label_nicotine_mgml <- ifelse(verified$exclude == 1, 0, ifelse(
  !is.na(verified$nicotine_mgml), as.numeric(verified$nicotine_mgml),
  as.numeric(verified$nicotine_percent)*10))
stopifnot(!anyDuplicated(verified$upc12),all(verified$upc12 %in% spec$upc12),
          all(verified$num_cartridges[verified$exclude==0]>0),
          all(verified$total_ml_per_sale[verified$exclude==0]>0),
          all(verified$label_nicotine_mgml[verified$exclude==0]>0),
          all(verified$num_cartridges[verified$exclude==1]==0),
          all(verified$total_ml_per_sale[verified$exclude==1]==0),
          all(verified$ml_per_cartridge[verified$exclude==1]==0),
          all(verified$label_nicotine_mgml[verified$exclude==1]==0),
          max(abs(verified$total_ml_per_sale-
                  verified$num_cartridges*verified$ml_per_cartridge))<1e-8)
idx <- match(verified$upc12,spec$upc12)
for (field in c('brand','type','num_cartridges','total_ml_per_sale',
                'ml_per_cartridge','label_nicotine_mgml','exclude','nicotine_source',
                'volume_source','brand_source','review_note'))
  spec[[field]][idx] <- verified[[field]]
spec$spec_source[idx] <- paste0('user_verified_',gsub('-', '_',as.character(verified$review_date)))
# The reviewed Mistic corrections are portable across smoke_demand and smoke_firm.
mistic <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','mistic_2026_12_22_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
mi <- match(mistic$upc12,spec$upc12)
stopifnot(nrow(mistic)==27L,!anyNA(mi),!anyDuplicated(mistic$upc12),
          all(spec$brand[mi]==mistic$brand),
          all(mistic$total_ml_per_sale==mistic$num_cartridges*mistic$ml_per_cartridge))
for (field in c('type','num_cartridges','total_ml_per_sale','ml_per_cartridge',
                'exclude','nic_mgml','nominal_nicotine_pct')) spec[[field]][mi] <- mistic[[field]]
spec$label_nicotine_mgml[mi] <- mistic$nic_mgml
spec$spec_source[mi] <- 'user_verified_2026_12_22'
fxn('6_nicotine_conversion_rules.R')
upc_corrections <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','nicotine_upc_corrections.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
spec <- apply_nicotine_rules(spec, old, review, upc_corrections)
# Reapplying the crosswalk to its own output must not change mg/mL.
stopifnot(isTRUE(all.equal(spec$nic_mgml,
  apply_nicotine_rules(spec, old, review, upc_corrections)$nic_mgml)))
write_csv(spec,spec_path)
write_csv(spec %>% select(upc12,brand,nicotine_product_line,nicotine_flavor,
  pre_conversion_nic_mgml,nominal_nicotine_pct,nominal_pct_origin,nicotine_basis,
  nic_mgml,nicotine_conversion_rule,nicotine_conversion_status,
  nicotine_conversion_source,markten_density_1_16_scenario_mgml),
  file.path(SUPPORT_DIR,'upc_master_fixed_specs','nicotine_conversion_crosswalk.csv'))
stopifnot(!anyDuplicated(spec$upc12),setequal(setdiff(unique(old$upc12),spec$upc12[spec$exclude==1]),
          spec$upc12[spec$exclude==0]),
          all(spec$exclude %in% c(0,1)),
          all(spec$total_ml_per_sale[spec$exclude==0]>0),
          all(spec$nic_mgml[spec$exclude==0]>0))
# One record per UPC, including zero-liquid hardware, is the fixed product master.
upc_master_fixed_specs <- spec %>% arrange(upc12)
output_dir <- file.path(SUPPORT_DIR,'upc_master_fixed_specs')
dir.create(output_dir,recursive=TRUE,showWarnings=FALSE)
save(upc_master_fixed_specs,file=file.path(output_dir,'upc_master_fixed_specs.RData'))
excluded_sales <- old %>% filter(upc12 %in% spec$upc12[spec$exclude==1]) %>%
  summarise(units=sum(units_sum),revenue_nom=sum(revenue_nom),revenue_real=sum(revenue_real))
x <- old %>% select(year_month,upc12,descr,units_sum,revenue_nom,revenue_real) %>%
  left_join(spec %>% select(upc12,brand,type,total_ml_per_sale,label_nicotine_mgml,
                            nic_mgml,nominal_nicotine_pct,nicotine_basis,
                            nicotine_conversion_status,nicotine_yield_mg_per_sale,exclude),by='upc12') %>%
  filter(exclude==0)
upc_month_t2 <- x %>% group_by(year_month,brand,upc12,type) %>%
  summarise(descr=first(descr),units_sum=sum(units_sum),
            mL_sum=sum(units_sum*total_ml_per_sale),
            revenue_nom=sum(revenue_nom),revenue_real=sum(revenue_real),
            nic_mg_sum=sum(units_sum*nicotine_yield_mg_per_sale),
            mL_sq_times_unit_sum=sum(units_sum*total_ml_per_sale^2),
            label_mg_per_mL=first(label_nicotine_mgml),
            nic_mgml=first(nic_mgml),
            nominal_nicotine_pct=first(nominal_nicotine_pct),
            nicotine_basis=first(nicotine_basis),
            nicotine_conversion_status=first(nicotine_conversion_status),
            .groups='drop') %>%
  mutate(month=as.Date(paste0(year_month,'-01')),
         deliv_mg_per_mL=nic_mg_sum/mL_sum)
chk <- upc_month_t2 %>% group_by(upc12) %>%
  summarise(n_volume=n_distinct(round(mL_sum/units_sum,6)),
            n_label=n_distinct(round(label_mg_per_mL,6)),
            n_physical=n_distinct(round(nic_mgml,6)),
            n_nominal_pct=n_distinct(round(nominal_nicotine_pct,6)),
            n_delivered=n_distinct(round(deliv_mg_per_mL,6)),.groups='drop')
stopifnot(all(chk$n_volume==1),all(chk$n_label==1),all(chk$n_physical==1),
          all(chk$n_nominal_pct==1),all(chk$n_delivered==1))

bt_month_t2 <- upc_month_t2 %>% group_by(year_month,brand,type) %>%
  summarise(nic_mgml=weighted.mean(nic_mgml,mL_sum),
            nominal_nicotine_pct=weighted.mean(nominal_nicotine_pct,mL_sum),
            across(c(units_sum,mL_sum,revenue_nom,revenue_real,nic_mg_sum,
                     mL_sq_times_unit_sum),sum),
            .groups='drop') %>%
  relocate(nic_mgml, nominal_nicotine_pct, .after=mL_sq_times_unit_sum) %>%
  mutate(month=as.Date(paste0(year_month,'-01')),
         price_per_mL=revenue_real/mL_sum,nic_mg_per_mL=nic_mg_sum/mL_sum,
         avg_mL_per_ecig=mL_sq_times_unit_sum/mL_sum,
         P_hom_cell=price_per_mL*avg_mL_per_ecig,
         N_hom_cell=nic_mg_per_mL*avg_mL_per_ecig) %>%
  group_by(month) %>% mutate(mL_share=mL_sum/sum(mL_sum)) %>% ungroup()
save(upc_month_t2,file=file.path(output_dir,'upc_month_t2_static.RData'))
save(bt_month_t2,file=file.path(output_dir,'bt_month_t2_static.RData'))
write_csv(chk,file.path(output_dir,'upc_time_invariance_check.csv'))
cart_counts <- upc_month_t2 %>%
  left_join(spec %>% select(upc12, num_cartridges), by='upc12') %>%
  group_by(year_month,type) %>%
  summarise(cart_sum=sum(units_sum*num_cartridges),
            units_sum=sum(units_sum),units_na_cart=0,
            mL_sum=sum(mL_sum),.groups='drop')
cart_dir <- file.path(PRELIM_DIR,'p_and_n_decomp_t2')
dir.create(cart_dir,recursive=TRUE,showWarnings=FALSE)
write_csv(cart_counts,file.path(cart_dir,'cart_counts_by_type_month.csv'))
cat('UPC-month rows:',nrow(upc_month_t2),'UPCs:',n_distinct(upc_month_t2$upc12),'\n')
cat('Hardware UPCs in specification map:',sum(spec$exclude==1),
    '; real sales removed from this input panel:',excluded_sales$revenue_real,'\n')
cat('Brand-month rows:',nrow(bt_month_t2),'\n')
cat('All included UPCs have one volume, label, and delivered concentration.\n')
