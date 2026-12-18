# Manual UPC research

`upc_specifications.xlsx` is the spreadsheet supplied by the researcher with manual UPC product research. It is raw research input. The single `UPC specs` sheet contains the manual research. Rows with a `review_date` contain later researcher confirmations; build step 6 applies those rows to the generated specification table.

The combined, fixed UPC specification table is generated data at `smoke_firm_dir/input/upc_master_fixed_specs/static_upc_specifications_1483.csv`. It includes spreadsheet decisions, other reviewed decisions, imputations, and pooled choices from the existing panel. The `spec_source`, `nicotine_source`, and `volume_source` columns identify each choice. Build step 6 reads this table and writes `smoke_firm_dir/input/upc_master_fixed_specs/upc_master_fixed_specs.RData` (one row per UPC) and the fixed UPC and brand panels in `smoke_firm_dir/input/upc_master_fixed_specs/`.

JUUL 5% and 3% pod confirmations dated 2026-12-14 include an explicit `nicotine_mgml` column (59 and 35 mg/mL). For reviewed rows with this value, the build uses it instead of multiplying `nicotine_percent` by 10. The percentage is by weight; the explicit value is per milliliter. Other reviewed rows still use the existing conversion.

The 2026-12-14 JUUL review also identifies `081991301269` as Classic Tobacco 4 pods, 3% (35 mg/mL), 2.8 mL per pack, and `081991301543` and `084004821894` as device-only kits. Device rows have no nicotine concentration or e-liquid volume in the research workbook; the generated specification table stores zeros for computational use and excludes them from liquid-product panels.
