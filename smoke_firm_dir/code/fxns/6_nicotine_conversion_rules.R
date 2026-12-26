# One UPC-level nicotine crosswalk. Percent is nominal percentage points, not
# necessarily w/v. Documented mg/mL values are applied once, without a second
# density adjustment. Descriptions are used only where they identify a line.
apply_nicotine_rules <- function(spec, raw_upc_month, review, upc_corrections = NULL) {
  key <- function(x) sprintf('%012.0f', as.numeric(as.character(x)))
  spec$upc12 <- key(spec$upc12)
  review$upc12 <- key(review$upc12)
  desc <- raw_upc_month |>
    dplyr::group_by(upc12) |>
    dplyr::summarise(product_description = paste(unique(stats::na.omit(descr)), collapse=' | '), .groups='drop')
  d <- toupper(desc$product_description[match(spec$upc12, desc$upc12)])
  d[is.na(d)] <- ''
  if (!'pre_conversion_nic_mgml' %in% names(spec))
    spec$pre_conversion_nic_mgml <- spec$label_nicotine_mgml
  base <- as.numeric(spec$pre_conversion_nic_mgml)
  # Reviewed entries override the prior map; retain their raw nominal percent.
  ri <- match(spec$upc12, review$upc12)
  reviewed <- !is.na(ri) & !is.na(review$review_date[ri]) &
    nzchar(as.character(review$review_date[ri]))
  base[reviewed] <- as.numeric(spec$label_nicotine_mgml[reviewed])
  explicit <- reviewed & !is.na(review$nicotine_mgml[ri])
  pct <- ifelse(reviewed & !is.na(review$nicotine_percent[ri]),
                as.numeric(review$nicotine_percent[ri]), base/10)
  pct_origin <- ifelse(reviewed & !is.na(review$nicotine_percent[ri]),
                       'research_workbook', 'reconstructed_from_prior_mgml')
  mg <- base
  mg[explicit] <- as.numeric(review$nicotine_mgml[ri[explicit]])
  basis <- rep('unknown', nrow(spec))
  line <- rep('unclassified', nrow(spec))
  flavor <- rep('unknown', nrow(spec))
  rule <- rep('retain_prior_mgml', nrow(spec))
  status <- rep('provisional_existing', nrow(spec))
  source <- rep(NA_character_, nrow(spec))
  if (any(explicit)) {
    rule[explicit] <- 'explicit_researched_mgml'
    status[explicit] <- 'user_verified'
    source[explicit] <- as.character(review$original_source_url[ri[explicit]])
  }
  assign_rule <- function(i, value, id, product_line, weight_basis, evidence, url,
                          nominal = NA_real_, nominal_origin = NA_character_) {
    i <- i & !explicit & spec$exclude == 0
    if (!any(i)) return(invisible(NULL))
    mg[i] <<- value
    rule[i] <<- id
    line[i] <<- product_line
    basis[i] <<- weight_basis
    status[i] <<- evidence
    source[i] <<- url
    if (!is.na(nominal)) {
      retain_researched <- pct_origin[i] == 'research_workbook' & !is.na(pct[i]) & abs(pct[i] - nominal) < 1e-8
      pct[i] <<- nominal
      pct_origin[i] <<- ifelse(retain_researched, 'research_workbook', nominal_origin)
    }
    invisible(NULL)
  }
  same <- function(x) !is.na(base) & abs(base-x)<1e-5
  vuse_solo <- 'https://www.accessdata.fda.gov/static/searchtobacco/2021/RJReynold-TPL-PM0000551-553-560.pdf'
  vuse_alto <- 'https://www.fda.gov/media/180160/download'
  vuse_vibe <- 'https://pmc.ncbi.nlm.nih.gov/articles/PMC10384956/'
  njoy <- 'https://www.jmir.org/2022/4/e33656/'
  logic <- 'https://www.fda.gov/media/157143/download'
  njoy_faq <- 'https://ptacts.uspto.gov/ptacts/public-informations/petitions/1463285/download-documents?artifactId=EgOBSFfnAO6_ka0SJjM2i3HkKkfqXEYA37VxH9M08YzIdXNZrf5XsAo'
  myblu <- 'https://pmc.ncbi.nlm.nih.gov/articles/PMC8964552/'
  leap <- 'https://help.leapvapor.com/hc/en-us/articles/360015617754-Do-Leap-Pods-have-nicotine'
  bidi <- 'https://pmc.ncbi.nlm.nih.gov/articles/PMC9160848/'
  brand <- toupper(spec$brand)
  line[brand=='JUUL' & spec$exclude==0] <- 'JUUL pod'
  basis[brand=='JUUL' & spec$exclude==0] <- 'w/w'
  vuse <- brand == 'VUSE'
  is_ciro <- vuse & grepl('CIRO|SOLO\\+',d)
  is_vibe <- vuse & grepl('VIBE|VS VB',d)
  is_alto <- vuse & grepl('ALTO',d)
  is_solo <- vuse & !is_ciro & !is_vibe & !is_alto &
    (grepl('SOLO',d) | (grepl('^(VUSE E-CGC|VUSE DVC|VUSE DVCC)',d) &
      grepl('^084920500',spec$upc12)))
  line[is_ciro] <- 'Vuse Ciro/Solo+'
  line[is_vibe] <- 'Vuse Vibe'
  line[is_alto] <- 'Vuse Alto'
  line[is_solo] <- 'Vuse Solo'
  early <- spec$upc12 %in% c('084920500050','084920500053','084920500055',
                              '084920500142','084920500145')
  assign_rule(early,57.4,'vuse_early_solo_kit_provisional','Vuse Solo', 'w/w',
              'provisional_nominal_and_line_extrapolation',vuse_solo,4.8,'product_line_inferred')
  assign_rule(is_solo & same(48) & !early,57.4,'vuse_solo_4_8','Vuse Solo','w/w',
              'product_line_extrapolation',vuse_solo,4.8,'product_line_inferred')
  assign_rule(is_vibe & same(30),36,'vuse_vibe_3','Vuse Vibe','w/w',
              'product_line_extrapolation',vuse_vibe,3,'product_line_inferred')
  assign_rule(is_ciro & same(15),17.7,'vuse_ciro_1_5','Vuse Ciro/Solo+','w/w',
              'product_line_extrapolation',vuse_vibe,1.5,'product_line_inferred')
  assign_rule(is_alto & same(50),57.8,'vuse_alto_5','Vuse Alto','w/w',
              'product_line_extrapolation',vuse_alto,5,'product_line_inferred')
  assign_rule(is_alto & same(24),27.4,'vuse_alto_2_4','Vuse Alto','w/w',
              'product_line_extrapolation',vuse_alto,2.4,'product_line_inferred')
  gold <- grepl('GOLDEN TOB|GOLD TOB',d)
  rich <- grepl('RICH TOB',d)
  flavor[is_alto & gold & !rich] <- 'Golden Tobacco'
  flavor[is_alto & rich & !gold] <- 'Rich Tobacco'
  flavor[is_alto & gold & rich] <- 'ambiguous Golden/Rich'
  assign_rule(is_alto & same(18) & gold & !rich,20.6,'vuse_alto_gold_1_8',
              'Vuse Alto','w/w','product_line_extrapolation',vuse_alto,1.8,'product_line_inferred')
  assign_rule(is_alto & same(18) & rich & !gold,20.5,'vuse_alto_rich_1_8',
              'Vuse Alto','w/w','product_line_extrapolation',vuse_alto,1.8,'product_line_inferred')
  assign_rule(is_alto & same(18) & !gold & !rich,20.55,'vuse_alto_other_1_8',
              'Vuse Alto','w/w','imputed_other_flavor',vuse_alto,1.8,'product_line_inferred')
  # User resolved the conflicting yearly descriptions for this UPC as Golden Tobacco.
  alto_golden_review <- spec$upc12 == '084920501976'
  assign_rule(alto_golden_review & same(18),20.6,'vuse_alto_gold_1_8_user_choice',
              'Vuse Alto','w/w','user_resolved_conflicting_descriptions',vuse_alto,
              1.8,'product_line_inferred')
  flavor[alto_golden_review] <- 'Golden Tobacco'
  # Other conflicting flavor descriptions remain unresolved.
  status[is_alto & same(18) & gold & rich & !alto_golden_review] <- 'ambiguous_flavor_review'
  brand_njoy <- brand == 'NJOY'
  ace <- brand_njoy & (grepl('ACE|NJOY POD CLASSIC',d) |
    grepl('^081997901(102|220|224)$',spec$upc12))
  daily <- brand_njoy & (grepl('DAILY',d) |
    spec$upc12 %in% c('081068702086','081068702088','081068702090',
                       '081536802142','081536802148'))
  line[ace] <- 'NJOY Ace'; line[daily] <- 'NJOY Daily'
  assign_rule(ace & same(24),28,'njoy_ace_2_4','NJOY Ace','w/w',
              'product_line_extrapolation',njoy,2.4,'product_line_inferred')
  assign_rule(ace & same(50),58,'njoy_ace_5','NJOY Ace','w/w',
              'product_line_extrapolation',njoy,5,'product_line_inferred')
  assign_rule(daily & same(45),51,'njoy_daily_4_5','NJOY Daily','w/w',
              'product_line_extrapolation',njoy,4.5,'product_line_inferred')
  rich_njoy <- grepl('RICH TOB',d)
  menthol_njoy <- grepl('MENTHOL|E-CG C-M',d)
  assign_rule(daily & same(60) & rich_njoy,69,'njoy_daily_extra_rich_6',
              'NJOY Daily Extra','w/w','product_line_extrapolation',njoy,6,'product_line_inferred')
  assign_rule(daily & same(60) & menthol_njoy & !rich_njoy,68,'njoy_daily_extra_menthol_6',
              'NJOY Daily Extra','w/w','product_line_extrapolation',njoy,6,'product_line_inferred')
  assign_rule(daily & same(60) & !rich_njoy & !menthol_njoy,68.5,'njoy_daily_extra_unknown_6',
              'NJOY Daily Extra','w/w','imputed_unidentified_flavor',njoy,6,'product_line_inferred')
  # Known older NJOY lines retain their manufacturer-documented 10x values.
  king <- brand_njoy & grepl('KING',d)
  recharge <- brand_njoy & (grepl('RECHARGE|RFL',d) |
    spec$upc12 %in% c('081068701684','081068701686','081068701688',
                       '081068701690','081068701692'))
  vape <- brand_njoy & grepl('NJOY VAPE',d)
  line[king & line=='unclassified'] <- 'NJOY King'
  line[recharge & line=='unclassified'] <- 'NJOY Recharge'
  line[vape & line=='unclassified'] <- 'NJOY Vape'
  # Manufacturer FAQ also resolves several old UPCs whose inherited labels
  # conflict with the named flavor/strength combination.
  king_menthol <- king & grepl('MENTHOL|E-CG MN KING',d) & same(45)
  assign_rule(king_menthol,30,'njoy_king_menthol_3','NJOY King','documented 10x',
              'product_line_extrapolation',njoy_faq,3,'product_line_inferred')
  assign_rule(recharge & grepl('GOLD TOB',d) & same(45),24,
              'njoy_recharge_gold_2_4','NJOY Recharge','documented 10x',
              'product_line_extrapolation',njoy_faq,2.4,'product_line_inferred')
  assign_rule(recharge & grepl('VANILLA',d) & same(30),18,
              'njoy_recharge_vanilla_1_8','NJOY Recharge','documented 10x',
              'product_line_extrapolation',njoy_faq,1.8,'product_line_inferred')
  verified_njoy_10x <- (king & ((grepl('BOLD',d) & same(45)) |
    (grepl('GOLD',d) & same(24)) | (grepl('MENTHOL|E-CG MN KING',d) & same(30))) |
    recharge & ((grepl('BOLD',d) & same(45)) |
    (grepl('GOLD',d) & same(24)) | (grepl('MENTHOL|MN RFL',d) & same(30)) |
    (grepl('VANILLA|POMEGRANATE',d) & same(18))) |
    vape & base %in% c(10,15)) &
    rule=='retain_prior_mgml'
  basis[verified_njoy_10x] <- 'documented 10x'
  rule[verified_njoy_10x] <- 'njoy_older_documented_10x'
  status[verified_njoy_10x] <- 'verified_ten_x_product_line'
  source[verified_njoy_10x] <- njoy_faq
  logic_brand <- brand == 'LOGIC'
  power <- logic_brand & grepl('LOGIC POWER',d)
  pro <- logic_brand & (grepl('LOGIC PRO|^LP ECGLC',d)) & !power
  line[power] <- 'Logic Power';line[pro] <- 'Logic Pro'
  assign_rule(power & same(24),27,'logic_power_2_4','Logic Power','w/w',
              'product_line_extrapolation',logic,2.4,'product_line_inferred')
  assign_rule(pro & same(18),20,'logic_pro_1_8','Logic Pro','w/w',
              'product_line_extrapolation',logic,1.8,'product_line_inferred')
  myblu_line <- brand == 'BLU' & grepl('MY BLU|MYBLU',d)
  intense <- myblu_line & grepl('INTENSE|POLAR MINT',d)
  line[myblu_line] <- 'myblu';line[intense] <- 'myblu Intense'
  verified_myblu <- myblu_line & base %in% c(12,24,25,36,40) & rule=='retain_prior_mgml'
  basis[verified_myblu] <- 'w/v';rule[verified_myblu] <- 'myblu_documented_10x'
  status[verified_myblu] <- 'verified_ten_x_product_line';source[verified_myblu] <- myblu
  leap_pod <- brand == 'LEAP' & grepl('POD',d) & same(48)
  line[leap_pod] <- 'Leap Pod';basis[leap_pod] <- 'documented 10x'
  rule[leap_pod] <- 'leap_pod_documented_10x';status[leap_pod] <- 'verified_ten_x_product_line';source[leap_pod] <- leap
  bidi_stick <- brand=='BIDI' & same(60)
  line[bidi_stick] <- 'BIDI Stick';basis[bidi_stick] <- 'documented 10x'
  rule[bidi_stick] <- 'bidi_stick_nominal_60';status[bidi_stick] <- 'verified_nominal_mgml'
  source[bidi_stick] <- bidi
  markten <- brand=='MARKTEN'
  status[markten & rule=='retain_prior_mgml'] <- 'suspected_weight_basis_review'
  blu_other <- brand=='BLU' & !myblu_line
  status[blu_other & rule=='retain_prior_mgml'] <- 'blu_line_basis_review'
  disposable <- spec$type=='Disposable' & rule=='retain_prior_mgml' & spec$exclude==0
  status[disposable] <- 'disposable_conversion_provisional'
  # Preserve an alternative density scenario for MarkTen; never use it in baseline.
  spec$markten_density_1_16_scenario_mgml <- ifelse(markten &
    !is.na(base) & base %in% c(24,25,35,40),base*1.16,NA_real_)
  # Exact UPC corrections supplied by the user take precedence over line rules.
  if (!is.null(upc_corrections)) {
    stopifnot(!anyDuplicated(upc_corrections$upc12),
              all(upc_corrections$upc12 %in% spec$upc12))
    ci <- match(upc_corrections$upc12,spec$upc12)
    stopifnot(all(spec$exclude[ci]==0),
              all(toupper(spec$brand[ci])=='LOGIC'))
    mg[ci] <- as.numeric(upc_corrections$nic_mgml)
    pct[ci] <- as.numeric(upc_corrections$nominal_nicotine_pct)
    pct_origin[ci] <- 'user_confirmed'
    line[ci] <- as.character(upc_corrections$product_line)
    basis[ci] <- ifelse(pct[ci]==2.4,'w/w','unknown')
    rule[ci] <- 'user_exact_upc_logic'
    status[ci] <- 'user_verified'
    source[ci] <- as.character(upc_corrections$source_note)
  }
  audited <- readr::read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs',
    'noninteger_nicotine_audit_overrides.csv'),
    col_types=readr::cols(upc12=readr::col_character(),.default=readr::col_guess()),
    show_col_types=FALSE)
  ai <- match(audited$upc12,spec$upc12)
  stopifnot(nrow(audited)==131L,!anyNA(ai),!anyDuplicated(audited$upc12),
            all(spec$brand[ai]==ifelse(!is.na(audited$corrected_brand) & nzchar(audited$corrected_brand),audited$corrected_brand,audited$brand)),all(spec$exclude[ai]==0),
            all(is.finite(audited$nic_mgml)),all(audited$nic_mgml>0),
            all(is.finite(audited$nominal_nicotine_pct)),all(audited$nominal_nicotine_pct>0))
  volume_review <- !is.na(audited$total_ml_per_sale)
  stopifnot(sum(volume_review)==71L,
            all(spec$total_ml_per_sale[ai[volume_review]]==audited$total_ml_per_sale[volume_review]))
  pack_review <- !is.na(audited$num_cartridges)
  stopifnot(sum(pack_review)==59L,
            all(spec$num_cartridges[ai[pack_review]]==audited$num_cartridges[pack_review]))
  mg[ai] <- audited$nic_mgml
  pct[ai] <- audited$nominal_nicotine_pct
  provisional_audited <- grepl('likely|provisional',audited$source_note,ignore.case=TRUE)
  pct_origin[ai] <- ifelse(provisional_audited,'user_selected_provisional','user_confirmed')
  rule[ai] <- ifelse(provisional_audited,'user_provisional_mgml','explicit_researched_mgml')
  status[ai] <- ifelse(provisional_audited,'provisional_user_selection','user_verified')
  source[ai] <- audited$source_note
  type_review <- !is.na(audited$type) & nzchar(audited$type)
  stopifnot(sum(type_review)==7L,all(spec$type[ai[type_review]]==audited$type[type_review]))
  line_review <- !is.na(audited$nicotine_product_line)
  line[ai[line_review]] <- audited$nicotine_product_line[line_review]
  flavor[ai[line_review]] <- audited$nicotine_flavor[line_review]
  basis[ai[line_review]] <- audited$nicotine_basis[line_review]
  nicotek <- readr::read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs',
    'nicotek_block_overrides.csv'),
    col_types=readr::cols(upc12=readr::col_character(),.default=readr::col_guess()),
    show_col_types=FALSE)
  if (all(!is.na(nicotek$num_cartridges))) {
    ni <- match(nicotek$upc12,spec$upc12)
    stopifnot(nrow(nicotek)==26L,!anyNA(ni),!anyDuplicated(nicotek$upc12),
              all(spec$type[ni]==nicotek$type),
              all(spec$total_ml_per_sale[ni]==nicotek$total_ml_per_sale),
              all(nicotek$nic_mgml==10*nicotek$nominal_nicotine_pct))
    mg[ni] <- nicotek$nic_mgml
    pct[ni] <- nicotek$nominal_nicotine_pct
    pct_origin[ni] <- 'user_midpoint'
    rule[ni] <- 'user_range_midpoint'
    status[ni] <- 'provisional_range_midpoint'
    source[ni] <- nicotek$source_note
  }
  # Preserve the 27 explicitly corrected Mistic values after line-based rules.
  mistic_path <- file.path(FIRM_DIR,'raw','manual_upc_specs','mistic_2026_12_22_overrides.csv')
  mistic <- readr::read_csv(mistic_path,
    col_types=readr::cols(upc12=readr::col_character(),.default=readr::col_guess()),
    show_col_types=FALSE)
  mi <- match(mistic$upc12,spec$upc12)
  stopifnot(nrow(mistic)==27L,!anyNA(mi),!anyDuplicated(mistic$upc12),
            all(spec$type[mi]==mistic$type),
            all(spec$total_ml_per_sale[mi]==mistic$total_ml_per_sale))
  mg[mi] <- mistic$nic_mgml
  pct[mi] <- mistic$nominal_nicotine_pct
  pct_origin[mi] <- ifelse(is.na(pct[mi]),'not_reported','user_confirmed_mgml')
  rule[mi] <- ifelse(mistic$exclude==1,'hardware_no_liquid','explicit_researched_mgml')
  status[mi] <- ifelse(mistic$exclude==1,'hardware_not_applicable','user_verified')
  source[mi] <- 'researcher-confirmed Mistic UPC correction'
  # Exact UPC corrections for nicotine-free BLU liquid refills.
  blu_path <- file.path(FIRM_DIR,'raw','manual_upc_specs','blu_zero_nicotine_overrides.csv')
  blu_zero <- readr::read_csv(blu_path,
    col_types=readr::cols(upc12=readr::col_character(),.default=readr::col_guess()),
    show_col_types=FALSE)
  bi <- match(blu_zero$upc12,spec$upc12)
  stopifnot(nrow(blu_zero)==5L,!anyNA(bi),!anyDuplicated(blu_zero$upc12),
            all(spec$exclude[bi]==0),all(spec$total_ml_per_sale[bi]>0),
            all(spec$type[bi]==blu_zero$type))
  mg[bi] <- 0; pct[bi] <- 0
  pct_origin[bi] <- 'user_confirmed'
  basis[bi] <- 'not_applicable'
  flavor[bi] <- blu_zero$flavor
  rule[bi] <- 'user_exact_upc_zero_nicotine'
  status[bi] <- 'user_verified'
  source[bi] <- 'researcher-confirmed zero nicotine BLU UPCs'
  # Reviewed BLU product identifications; leave the unknown starter-kit strength unresolved.
  blu_review <- readr::read_csv(file.path(FIRM_DIR,'raw','manual_upc_specs',
    'blu_product_identification_overrides.csv'),
    col_types=readr::cols(upc12=readr::col_character(),.default=readr::col_guess()),
    show_col_types=FALSE)
  known_blu <- !is.na(blu_review$nic_mgml)
  bri <- match(blu_review$upc12[known_blu],spec$upc12)
  stopifnot(nrow(blu_review)==49L,sum(known_blu)==49L,!anyNA(bri),
            all(spec$type[bri]==blu_review$type[known_blu]))
  mg[bri] <- blu_review$nic_mgml[known_blu]
  pct[bri] <- blu_review$nominal_nicotine_pct[known_blu]
  pct_origin[bri] <- ifelse(blu_review$strength_status[known_blu]=='user_confirmed',
                           'user_confirmed','provisional_recommended')
  rule[bri] <- ifelse(blu_review$strength_status[known_blu]=='user_confirmed',
                      'explicit_researched_mgml','retain_prior_mgml')
  status[bri] <- ifelse(blu_review$strength_status[known_blu]=='user_confirmed',
                        'user_verified','provisional_existing')
  source[bri] <- 'researcher BLU UPC identification and strength review'
  hardware <- spec$exclude==1
  mg[hardware] <- 0; pct[hardware] <- 0
  pct_origin[hardware] <- 'not_applicable'
  basis[hardware] <- 'not_applicable';status[hardware] <- 'hardware_not_applicable'
  rule[hardware] <- 'hardware_no_liquid';line[hardware] <- 'Hardware'
  non_ecig <- spec$exclude==1 & spec$type=='Out of scope'
  rule[non_ecig] <- 'non_ecigarette_excluded'
  status[non_ecig] <- 'not_ecigarette'
  line[non_ecig] <- 'Out of scope'
  source[non_ecig] <- 'researcher-confirmed not an e-cigarette'
  spec$nominal_nicotine_pct <- as.numeric(pct)
  spec$nominal_pct_origin <- pct_origin
  spec$nicotine_basis <- basis
  spec$nicotine_product_line <- line
  spec$nicotine_flavor <- flavor
  spec$nicotine_conversion_rule <- rule
  spec$nicotine_conversion_status <- status
  spec$nicotine_conversion_source <- source
  spec$nic_mgml <- as.numeric(mg)
  spec$label_nicotine_mgml <- spec$nic_mgml # compatibility alias
  spec$delivered_mgml <- spec$nic_mgml * 0.68
  spec$nicotine_content_mg_per_sale <- spec$nic_mgml * spec$total_ml_per_sale
  spec$nicotine_yield_mg_per_sale <- spec$delivered_mgml * spec$total_ml_per_sale
  stopifnot(!anyDuplicated(spec$upc12),
            all(spec$nic_mgml[hardware] == 0),
            all(spec$nominal_nicotine_pct[hardware] == 0),
            all(is.finite(spec$nic_mgml[!hardware])),
            all(spec$nic_mgml[!hardware]>=0),
            all(spec$nic_mgml[!hardware & !(spec$upc12 %in% blu_zero$upc12)]>0),
            all(spec$nominal_nicotine_pct[!hardware & !is.na(spec$nominal_nicotine_pct)]>=0),
            all(spec$nominal_nicotine_pct[!hardware & !is.na(spec$nominal_nicotine_pct)]<20),
            all(abs(spec$nicotine_content_mg_per_sale[!hardware] -
              spec$nic_mgml[!hardware]*spec$total_ml_per_sale[!hardware])<1e-8))
  spec
}
