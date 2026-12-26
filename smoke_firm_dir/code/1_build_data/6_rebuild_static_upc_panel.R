# Rebuild UPC-month and brand-month panels using one fixed spec per UPC.
# Run from smoke_firm repository root. The source panel is retained separately.
suppressPackageStartupMessages({library(dplyr);library(readr)})
source('smoke_firm_dir/code/fxns/1_paths.R')
e <- new.env(parent=emptyenv())
load(if (SPECS_VERSION == 'fixed') file.path(PRE_SPEC_DIR, 'upc_month_t2_pre_specs.RData') else file.path(SUPPORT_DIR,'upc_month_niccorr_from_full.RData'),envir=e)
old <- e$upc_month_t2
spec_path <- file.path(SUPPORT_DIR,'upc_master_fixed_specs','static_upc_specifications_1483.csv')
if (SPECS_VERSION == 'fixed') {
  if (!file.exists(DEMAND_SPEC_PATH)) stop('Corrected demand UPC correspondence missing: ', DEMAND_SPEC_PATH)
  spec <- read_csv(DEMAND_SPEC_PATH,
    col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
  stopifnot(nrow(spec)==1483L,!anyDuplicated(spec$upc12),
    all(grepl('^[0-9]{12}$',spec$upc12)),
    all(spec$exclude %in% 0:1),
    all(spec$total_ml_per_sale[spec$exclude==0]>0),
    all(spec$total_ml_per_sale[spec$exclude==1]==0),
    all(spec$nic_mgml[spec$exclude==1]==0),
    all(spec$type[spec$nicotine_product_line=='Hardware']=='Hardware'),
    all(old$upc12 %in% spec$upc12))
  cat('Fixed UPC correspondence:', DEMAND_SPEC_PATH, '\n')
} else {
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
blu_zero <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','blu_zero_nicotine_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
bi <- match(blu_zero$upc12,spec$upc12)
stopifnot(nrow(blu_zero)==5L,!anyNA(bi),!anyDuplicated(blu_zero$upc12),
          all(spec$brand[bi]=='BLU'),all(spec$exclude[bi]==0),
          all(spec$total_ml_per_sale[bi]>0),all(blu_zero$nic_mgml==0),
          all(blu_zero$nominal_nicotine_pct==0))
spec$label_nicotine_mgml[bi] <- 0
spec$nic_mgml[bi] <- 0
spec$nominal_nicotine_pct[bi] <- 0
spec$spec_source[bi] <- 'user_verified_2026_12_24'
blu_review <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','blu_product_identification_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
bri <- match(blu_review$upc12,spec$upc12)
known_blu <- !is.na(blu_review$nic_mgml)
stopifnot(nrow(blu_review)==49L,!anyNA(bri),!anyDuplicated(blu_review$upc12),
          all(spec$brand[bri]=='BLU'),sum(known_blu)==49L,
          all(spec$exclude[bri[blu_review$type!='Hardware']]==0),
          all(spec$total_ml_per_sale[bri[blu_review$type!='Hardware']]>0))
k <- bri[known_blu]
spec$type[k] <- blu_review$type[known_blu]
volume_review <- !is.na(blu_review$total_ml_per_sale)
stopifnot(sum(volume_review)==5L,
          all(blu_review$total_ml_per_sale[volume_review]==
              blu_review$num_cartridges[volume_review]*blu_review$ml_per_cartridge[volume_review]))
spec$num_cartridges[bri[volume_review]] <- blu_review$num_cartridges[volume_review]
spec$total_ml_per_sale[bri[volume_review]] <- blu_review$total_ml_per_sale[volume_review]
spec$ml_per_cartridge[bri[volume_review]] <- blu_review$ml_per_cartridge[volume_review]
hardware_review <- bri[blu_review$type=='Hardware']
stopifnot(length(hardware_review)==4L)
spec$num_cartridges[hardware_review] <- 0
spec$total_ml_per_sale[hardware_review] <- 0
spec$ml_per_cartridge[hardware_review] <- 0
spec$exclude[hardware_review] <- 1
spec$label_nicotine_mgml[k] <- blu_review$nic_mgml[known_blu]
spec$nic_mgml[k] <- blu_review$nic_mgml[known_blu]
spec$nominal_nicotine_pct[k] <- blu_review$nominal_nicotine_pct[known_blu]
spec$spec_source[k] <- 'user_reviewed_2026_12_24'
spec$review_note[bri] <- paste(blu_review$product_identification,blu_review$strength_status,sep='; ')
non_ecig <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','non_ecig_upc_exclusions.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
nei <- match(non_ecig$upc12,spec$upc12)
stopifnot(nrow(non_ecig)==1L,!anyNA(nei),all(spec$brand[nei]==non_ecig$prior_brand))
spec$type[nei] <- 'Out of scope'
spec$num_cartridges[nei] <- 0
spec$total_ml_per_sale[nei] <- 0
spec$ml_per_cartridge[nei] <- 0
spec$label_nicotine_mgml[nei] <- 0
spec$nic_mgml[nei] <- 0
spec$nominal_nicotine_pct[nei] <- 0
spec$exclude[nei] <- 1
spec$spec_source[nei] <- 'user_verified_2026_12_24'
spec$review_note[nei] <- non_ecig$reason
vapin_hardware <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs',
  'vapin_plus_empty_hardware_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
vhi <- match(vapin_hardware$upc12,spec$upc12)
stopifnot(nrow(vapin_hardware)==2L,!anyNA(vhi),!anyDuplicated(vapin_hardware$upc12),
  all(spec$brand[vhi]==vapin_hardware$brand))
spec$type[vhi] <- 'Hardware'
spec$num_cartridges[vhi] <- 0
spec$total_ml_per_sale[vhi] <- 0
spec$ml_per_cartridge[vhi] <- 0
spec$label_nicotine_mgml[vhi] <- 0
spec$nic_mgml[vhi] <- 0
spec$nominal_nicotine_pct[vhi] <- 0
spec$exclude[vhi] <- 1L
spec$volume_source[vhi] <- 'user_confirmed_empty_tank'
spec$spec_source[vhi] <- 'user_reviewed_2026_12_24'
spec$review_note[vhi] <- vapin_hardware$product_identification
audited_pack <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs',
  'noninteger_nicotine_audit_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
pack_review <- !is.na(audited_pack$num_cartridges)
pi <- match(audited_pack$upc12[pack_review],spec$upc12)
stopifnot(sum(pack_review)==59L,!anyNA(pi),
  all(audited_pack$total_ml_per_sale[pack_review]==
    audited_pack$num_cartridges[pack_review]*audited_pack$ml_per_cartridge[pack_review]))
spec$num_cartridges[pi] <- audited_pack$num_cartridges[pack_review]
spec$total_ml_per_sale[pi] <- audited_pack$total_ml_per_sale[pack_review]
spec$ml_per_cartridge[pi] <- audited_pack$ml_per_cartridge[pack_review]
spec$volume_source[pi] <- 'user_confirmed_total_ml'
spec$spec_source[pi] <- 'user_reviewed_2026_12_24'
spec$review_note[pi] <- audited_pack$source_note[pack_review]
brand_review <- !is.na(audited_pack$corrected_brand) & nzchar(audited_pack$corrected_brand)
type_review <- !is.na(audited_pack$type) & nzchar(audited_pack$type)
stopifnot(sum(brand_review)==13L,sum(type_review)==7L)
bi <- match(audited_pack$upc12[brand_review],spec$upc12)
ti <- match(audited_pack$upc12[type_review],spec$upc12)
stopifnot(!anyNA(bi),!anyNA(ti))
spec$brand[bi] <- audited_pack$corrected_brand[brand_review]
spec$brand_source[bi] <- 'user_identified'
spec$type[ti] <- audited_pack$type[type_review]
spec$review_note[bi] <- audited_pack$source_note[brand_review]
nicotek <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','nicotek_block_overrides.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
if (all(!is.na(nicotek$num_cartridges))) {
  ni <- match(nicotek$upc12,spec$upc12)
  stopifnot(nrow(nicotek)==26L,!anyNA(ni),!anyDuplicated(nicotek$upc12),
    all(!is.na(nicotek$num_cartridges)),all(nicotek$num_cartridges %in% 1:3),
    all(abs(nicotek$total_ml_per_sale-nicotek$num_cartridges*nicotek$ml_per_cartridge)<1e-8),
    all(spec$brand[ni]==nicotek$brand),all(spec$exclude[ni]==0))
  spec$type[ni] <- nicotek$type
  spec$num_cartridges[ni] <- nicotek$num_cartridges
  spec$total_ml_per_sale[ni] <- nicotek$total_ml_per_sale
  spec$ml_per_cartridge[ni] <- nicotek$ml_per_cartridge
  spec$spec_source[ni] <- 'user_reviewed_2026_12_24'
  spec$review_note[ni] <- nicotek$source_note
}
fxn('6_nicotine_conversion_rules.R')
upc_corrections <- read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs','nicotine_upc_corrections.csv'),
  col_types=cols(upc12=col_character(),.default=col_guess()),show_col_types=FALSE)
spec <- apply_nicotine_rules(spec, old, review, upc_corrections)
# Reapplying the crosswalk to its own output must not change mg/mL.
stopifnot(isTRUE(all.equal(spec$nic_mgml,
  apply_nicotine_rules(spec, old, review, upc_corrections)$nic_mgml)))
}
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
          all(spec$nic_mgml[spec$exclude==0]>=0),
          all(spec$nic_mgml[spec$exclude==0 & !is.na(spec$nominal_nicotine_pct) &
                            spec$nominal_nicotine_pct>0]>0))
# One record per UPC, including zero-liquid hardware, is the fixed product master.
upc_master_fixed_specs <- spec %>% arrange(upc12)
output_dir <- file.path(SUPPORT_DIR,'upc_master_fixed_specs')
dir.create(output_dir,recursive=TRUE,showWarnings=FALSE)
save(upc_master_fixed_specs,file=file.path(output_dir,'upc_master_fixed_specs.RData'))
excluded_sales <- old %>% filter(upc12 %in% spec$upc12[spec$exclude==1]) %>%
  summarise(units=sum(units_sum),revenue_nom=sum(revenue_nom),revenue_real=sum(revenue_real))
if (SPECS_VERSION == 'fixed') {
  # All attributes were joined in smoke_demand and carried through step 5a.
  needed <- c('brand','type','product_format','total_ml_per_sale','label_nicotine_mgml',
              'nic_mgml','nominal_nicotine_pct','nicotine_basis',
              'nicotine_conversion_status','nicotine_yield_mg_per_sale',
              'num_cartridges')
  stopifnot(all(needed %in% names(old)), all(old$total_ml_per_sale>0))
  x <- old
} else {
  x <- old %>% select(year_month,upc12,descr,units_sum,revenue_nom,revenue_real) %>%
    left_join(spec %>% select(upc12,brand,type,total_ml_per_sale,label_nicotine_mgml,
                              nic_mgml,nominal_nicotine_pct,nicotine_basis,
                              nicotine_conversion_status,nicotine_yield_mg_per_sale,exclude),by='upc12') %>%
    filter(exclude==0)
}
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
            product_format=if (SPECS_VERSION == 'fixed') first(product_format) else NA_character_,
            num_cartridges=if (SPECS_VERSION == 'fixed') first(num_cartridges) else
              spec$num_cartridges[match(first(upc12), spec$upc12)],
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
  group_by(year_month,type) %>%
  summarise(cart_sum=sum(units_sum*num_cartridges),
            units_sum=sum(units_sum),units_na_cart=0,
            mL_sum=sum(mL_sum),.groups='drop')
cart_dir <- file.path(PRELIM_DIR,'p_and_n_decomp_t2')
dir.create(cart_dir,recursive=TRUE,showWarnings=FALSE)
write_csv(cart_counts,file.path(cart_dir,'cart_counts_by_type_month.csv'))
cat('UPC-month rows:',nrow(upc_month_t2),'UPCs:',n_distinct(upc_month_t2$upc12),'\n')
cat('Excluded UPCs in specification map:',sum(spec$exclude==1),
    '; real sales removed from this input panel:',excluded_sales$revenue_real,'\n')
cat('Brand-month rows:',nrow(bt_month_t2),'\n')
cat('All included UPCs have one volume, label, and delivered concentration.\n')
