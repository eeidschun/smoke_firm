## ============================================================================
## Central path constants for the smoke_firm pipeline.
##
## Source this at the top of every script:
##     source("smoke_firm_dir/code/fxns/1_paths.R")
##
## Scripts are run from the REPOSITORY ROOT (the folder that contains
## smoke_firm_dir/). Running from inside smoke_firm_dir/ also works.
##
## Exposes (all absolute after normalizePath):
##   FIRM_DIR     smoke_firm_dir/                     the working copy
##   CODE_DIR     smoke_firm_dir/code/
##   FXN_DIR      smoke_firm_dir/code/fxns/           shared function files
##   SUPPORT_DIR  smoke_firm_dir/input/               support files + built panels
##   OUT_DIR      smoke_firm_dir/output/
##   PRELIM_DIR   smoke_firm_dir/output/prelim_analysis/
##   RAW_DIR      smoke_firm_dir/raw/1_store_week_upc/ full_*_7467_*.RData (gitignored)
##   fxn("2_upc_overrides.R")                         source a sibling function file
## ============================================================================

local({
  root <- if (dir.exists("smoke_firm_dir"))                 "smoke_firm_dir"
          else if (dir.exists(file.path("code", "fxns")))   "."
          else stop("1_paths.R: run from the repository root (the folder containing ",
                    "smoke_firm_dir/), or from inside smoke_firm_dir/.", call. = FALSE)
  assign("FIRM_DIR", normalizePath(root, mustWork = TRUE), envir = .GlobalEnv)
})

CODE_DIR    <- file.path(FIRM_DIR, "code")
FXN_DIR     <- file.path(CODE_DIR, "fxns")
SUPPORT_DIR <- file.path(FIRM_DIR, "input")
OUT_DIR     <- file.path(FIRM_DIR, "output")
PRELIM_DIR  <- file.path(OUT_DIR, "prelim_analysis")
SPECS_VERSION <- Sys.getenv("SMOKE_SPECS_VERSION", "fixed")
stopifnot(SPECS_VERSION %in% c("legacy", "fixed"))
panel_path <- function(kind = c("brand", "upc")) {
  kind <- match.arg(kind)
  if (SPECS_VERSION == "fixed")
    return(file.path(SUPPORT_DIR, "upc_master_fixed_specs",
      if (kind == "brand") "bt_month_t2_static.RData" else "upc_month_t2_static.RData"))
  file.path(SUPPORT_DIR,
    if (kind == "brand") "bt_month_t2_niccorr_from_full.RData" else "upc_month_niccorr_from_full.RData")
}
RAW_DIR     <- file.path(FIRM_DIR, "raw", "1_store_week_upc")
PRE_SPEC_DIR <- file.path(SUPPORT_DIR, "upc_master_fixed_specs", "2_upc_monthly")
NCP_NUMERATOR_PATH <- file.path(SUPPORT_DIR, if (SPECS_VERSION == "fixed") "upc_master_fixed_specs" else "", "avg_mL_by_hh_in_ncp.RData")
DEMAND_SPEC_PATH <- Sys.getenv("SMOKE_DEMAND_UPC_SPEC_PATH",
  file.path(dirname(dirname(FIRM_DIR)), "smoke_demand", "raw", "prod_attr",
            "manual_upc_specs", "corrected_upc_specifications.csv"))
## Read the old location while a checkout is being migrated.
if (length(list.files(RAW_DIR, pattern = "^full_.*7467.*\\.RData$")) == 0L) {
  legacy_raw <- file.path(FIRM_DIR, "raw", "cleaned_RMS")
  if (length(list.files(legacy_raw, pattern = "^full_.*7467.*\\.RData$"))) RAW_DIR <- legacy_raw
}

fxn <- function(name) source(file.path(FXN_DIR, name))
