# Fixed-spec pipeline: collapse corrected store-week-UPC extracts to UPC-month sales.
# Product attributes come from the single smoke_demand correspondence in step 6.
suppressPackageStartupMessages(library(data.table))
source('smoke_firm_dir/code/fxns/1_paths.R')
stopifnot(SPECS_VERSION == 'fixed', file.exists(DEMAND_SPEC_PATH))
spec <- read.csv(DEMAND_SPEC_PATH, colClasses=c(upc12='character'))
stopifnot(nrow(spec)==1483L, !anyDuplicated(spec$upc12))
files <- sort(list.files(RAW_DIR, '^full_.*7467.*\\.RData$', full.names=TRUE))
stopifnot(length(files)==11L)

collapse_one <- function(path) {
  e <- new.env(parent=baseenv())
  loaded <- load(path, envir=e)
  stopifnot('rms_w_attr' %in% loaded)
  x <- as.data.table(e$rms_w_attr)
  needed <- c('upc','year_month','prod_type','units','price_d_prmult',
              'infl_mult','product_descr')
  stopifnot(all(needed %in% names(x)))
  x <- x[prod_type=='ec' & !is.na(units) & units>0 &
         !is.na(infl_mult) & infl_mult>0]
  x[, upc12 := sprintf('%012.0f', as.numeric(as.character(upc)))]
  x <- x[upc12 %chin% spec$upc12]
  stopifnot(nrow(x)>0L, all(grepl('^[0-9]{12}$',x$upc12)),
            all(is.finite(x$price_d_prmult)), all(x$price_d_prmult>=0))
  out <- x[, .(descr={d <- product_descr[!is.na(product_descr) &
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
          all(is.finite(upc_month_t2$revenue_nom)),
          all(is.finite(upc_month_t2$revenue_real)))
setorder(upc_month_t2,year_month,upc12)
output <- file.path(PRE_SPEC_DIR,'upc_month_t2_pre_specs.RData')
dir.create(dirname(output),recursive=TRUE,showWarnings=FALSE)
save(upc_month_t2,file=output)
cat('Wrote',output,'rows:',nrow(upc_month_t2),
    'UPCs:',uniqueN(upc_month_t2$upc12),'\n')
