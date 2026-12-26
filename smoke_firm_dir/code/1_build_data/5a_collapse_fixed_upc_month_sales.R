# Fixed-spec pipeline: collapse corrected store-week-UPC extracts to UPC-month sales.
# Carry product attributes already joined in smoke_demand through this collapse.
suppressPackageStartupMessages(library(data.table))
source('smoke_firm_dir/code/fxns/1_paths.R')
stopifnot(SPECS_VERSION == 'fixed', file.exists(DEMAND_SPEC_PATH))
spec_ids <- read.csv(DEMAND_SPEC_PATH, colClasses=c(upc12='character'))$upc12
stopifnot(!anyDuplicated(spec_ids))
files <- sort(list.files(RAW_DIR, '^full_.*7467.*\\.RData$', full.names=TRUE))
stopifnot(length(files)==11L)

collapse_one <- function(path) {
  e <- new.env(parent=baseenv())
  loaded <- load(path, envir=e)
  stopifnot('rms_w_attr' %in% loaded)
  x <- as.data.table(e$rms_w_attr)
  attributes <- c('brand_descr_f','ecig_type_f','ecig_product_format_f','num_cartridges_f',
                  'liq_total_f','ecig_label_nic_mgml_f','nic_mg_per_ml_f',
                  'nic_nominal_pct_f','nic_pct_basis_f','nic_conversion_status_f',
                  'nic_yield_tot_f','ecig_spec_included_f')
  needed <- c('upc','year_month','prod_type','units','price_d_prmult',
              'infl_mult','product_descr',attributes)
  stopifnot(all(needed %in% names(x)))
  x[, upc12 := sprintf('%012.0f', as.numeric(as.character(upc)))]
  missing_specs <- x[prod_type=='ec' & upc12 %chin% spec_ids &
                       !(ecig_spec_included_f %in% TRUE), unique(upc12)]
  if (length(missing_specs))
    stop(basename(path), ': corrected attributes missing for UPCs: ',
         paste(head(missing_specs,10L),collapse=', '))
  x <- x[prod_type=='ec' & ecig_spec_included_f %in% TRUE &
         !is.na(liq_total_f) & liq_total_f>0 & !is.na(units) & units>0 &
         !is.na(infl_mult) & infl_mult>0]
  # Every retained UPC has one fixed attribute value across store-week rows.
  check <- x[, lapply(.SD, uniqueN), by=upc12, .SDcols=attributes]
  stopifnot(all(as.matrix(check[, -'upc12'])==1L))
  stopifnot(nrow(x)>0L, all(grepl('^[0-9]{12}$',x$upc12)),
            all(is.finite(x$price_d_prmult)), all(x$price_d_prmult>=0))
  out <- x[, .(brand=brand_descr_f[1L], type=ecig_type_f[1L],
                product_format=ecig_product_format_f[1L],
                num_cartridges=num_cartridges_f[1L],
                total_ml_per_sale=liq_total_f[1L],
                label_nicotine_mgml=ecig_label_nic_mgml_f[1L],
                nic_mgml=nic_mg_per_ml_f[1L],
                nominal_nicotine_pct=nic_nominal_pct_f[1L],
                nicotine_basis=nic_pct_basis_f[1L],
                nicotine_conversion_status=nic_conversion_status_f[1L],
                nicotine_yield_mg_per_sale=nic_yield_tot_f[1L],
                descr={d <- product_descr[!is.na(product_descr) &
                                            nzchar(trimws(product_descr))];
                       if (length(d)) d[1L] else NA_character_},
                units_sum=sum(units),
                revenue_nom=sum(units*price_d_prmult),
                revenue_real=sum(units*price_d_prmult/infl_mult)),
           by=.(year_month,upc12)]
  stopifnot(abs(sum(out$units_sum)-sum(x$units))<1e-6)
  cat(basename(path),'UPC-month rows:',nrow(out),'\n')
  rm(x,e);gc(verbose=FALSE)
  out
}

upc_month_t2 <- rbindlist(lapply(files,collapse_one), use.names=TRUE)
stopifnot(!anyDuplicated(upc_month_t2[,.(year_month,upc12)]),
          all(upc_month_t2$total_ml_per_sale>0),
          all(!is.na(upc_month_t2$type)),
          all(is.finite(upc_month_t2$revenue_nom)),
          all(is.finite(upc_month_t2$revenue_real)))
setorder(upc_month_t2,year_month,upc12)
output <- file.path(PRE_SPEC_DIR,'upc_month_t2_pre_specs.RData')
dir.create(dirname(output),recursive=TRUE,showWarnings=FALSE)
save(upc_month_t2,file=output)
cat('Wrote',output,'rows:',nrow(upc_month_t2),
    'UPCs:',uniqueN(upc_month_t2$upc12),'\n')
