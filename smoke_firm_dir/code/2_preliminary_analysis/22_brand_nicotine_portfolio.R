# Monthly brand portfolios from the fixed UPC-month panel. Each active UPC counts
# once per month; no sales weighting or store-breadth threshold is applied.
rm(list = ls())
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(ggplot2); library(lubridate); library(readr)})
source('smoke_firm_dir/code/fxns/1_paths.R')
stopifnot(SPECS_VERSION == 'fixed')
load(panel_path('upc'))  # upc_month_t2
out_dir <- Sys.getenv('SMOKE_PORTFOLIO_OUTPUT_DIR',
                      file.path(PRELIM_DIR, 'brand_nicotine_portfolio'))
dir.create(out_dir, recursive=TRUE, showWarnings=FALSE)

upc_month <- upc_month_t2 %>%
  mutate(brand=trimws(as.character(brand)), month=as.Date(month)) %>%
  filter(!is.na(brand), brand != '', brand != 'UNKNOWN',
         units_sum > 0, mL_sum > 0, is.finite(nic_mgml)) %>%
  group_by(brand, upc12, month) %>%
  summarise(nic_mgml=first(nic_mgml), n_strengths=n_distinct(nic_mgml),
            .groups='drop')
stopifnot(nrow(upc_month)>0L, all(upc_month$n_strengths==1L),
          !anyDuplicated(upc_month[c('brand','upc12','month')]))
last_sample_month <- max(upc_month$month)
brand_order <- upc_month %>% count(brand, name='upc_months') %>%
  arrange(desc(upc_months),brand) %>% pull(brand)
upc_month <- upc_month %>% mutate(brand=factor(brand,levels=brand_order))
brand_ranges <- upc_month %>% group_by(brand) %>%
  summarise(first_month=min(month),last_month=max(month),.groups='drop')
all_months <- seq.Date(min(upc_month$month),last_sample_month,by='month')
figure_height <- max(8, ceiling(length(brand_order)/4)*2.25)
brand_theme <- theme_minimal(base_size=10) +
  theme(panel.grid.minor=element_blank(),strip.text=element_text(face='bold'),
        legend.position='bottom',plot.title.position='plot',
        plot.background=element_rect(fill='white',colour=NA),
        panel.background=element_rect(fill='white',colour=NA))

# Figure 1: monthly active UPC counts by mutually exclusive strength ranges.
band_names <- c('<=10','>10 to 30','>30 to <50','50+')
band_colors <- c('<=10'='#2166ac','>10 to 30'='#67a9cf',
                 '>30 to <50'='#ef8a62','50+'='#b2182b')
counts <- upc_month %>%
  mutate(strength_band=case_when(nic_mgml<=10 ~ band_names[1],
                                nic_mgml<=30 ~ band_names[2],
                                nic_mgml<50 ~ band_names[3],
                                TRUE ~ band_names[4])) %>%
  count(brand,month,strength_band,name='active_upcs')
count_grid <- expand_grid(brand=brand_order,month=all_months,
                          strength_band=band_names) %>%
  mutate(brand=factor(brand,levels=brand_order)) %>%
  left_join(brand_ranges,by='brand') %>%
  filter(month>=first_month,month<=last_month) %>%
  select(-first_month,-last_month) %>%
  left_join(counts,by=c('brand','month','strength_band')) %>%
  mutate(active_upcs=coalesce(active_upcs,0L),
         strength_band=factor(strength_band,levels=band_names))
write_csv(count_grid,file.path(out_dir,'active_upcs_by_brand_strength_month.csv'))
p1 <- ggplot(count_grid,aes(month,active_upcs,fill=strength_band)) +
  geom_area(position='stack',linewidth=0) +
  facet_wrap(~brand,ncol=4,scales='free_y') +
  scale_fill_manual(values=band_colors,name='Nicotine (mg/mL)',drop=FALSE) +
  scale_x_date(date_breaks='3 years',date_labels='%Y') +
  labs(title='Active e-cigarette UPCs by nicotine strength and brand',
       subtitle='One count per UPC with positive monthly sales; no sales or store weighting.',
       x=NULL,y='Active UPCs') + brand_theme

ggsave(file.path(out_dir,'active_upcs_by_brand_strength.png'),p1,
       width=20,height=figure_height,dpi=160,limitsize=FALSE)

# Figure 2: cohorts are defined from observed UPC sales months. Continuing
# requires activity in the immediately preceding month. A one-month UPC can
# be both newly introduced and withdrawn. End-of-sample exits are censored.
life <- upc_month %>% group_by(brand,upc12) %>%
  mutate(first_month=min(month),last_month=max(month)) %>% ungroup()
prior <- life %>% transmute(brand,upc12,month=month %m+% months(1),
                            continuing=TRUE)
life <- life %>% left_join(prior,by=c('brand','upc12','month')) %>%
  mutate(continuing=coalesce(continuing,FALSE),
         new=month==first_month,
         withdrawn=month==last_month & month<last_sample_month)
cohorts <- bind_rows(
  life %>% filter(continuing) %>% transmute(brand,month,cohort='Continuing',nic_mgml),
  life %>% filter(new) %>% transmute(brand,month,cohort='Newly introduced',nic_mgml),
  life %>% filter(withdrawn) %>% transmute(brand,month,cohort='Withdrawn',nic_mgml)) %>%
  group_by(brand,month,cohort) %>%
  summarise(mean_mgml=mean(nic_mgml),n_upcs=n(),.groups='drop') %>%
  mutate(cohort=factor(cohort,levels=c('Continuing','Newly introduced','Withdrawn')))
write_csv(cohorts,file.path(out_dir,'mean_nicotine_by_brand_upc_cohort_month.csv'))
cohort_colors <- c('Continuing'='#2166ac','Newly introduced'='#d95f02',
                   'Withdrawn'='#7570b3')
p2 <- ggplot(cohorts,aes(month,mean_mgml,color=cohort)) +
  geom_line(data=filter(cohorts,cohort=='Continuing'),linewidth=.55) +
  geom_point(size=.8,alpha=.8) +
  facet_wrap(~brand,ncol=4) +
  scale_color_manual(values=cohort_colors,name=NULL) +
  scale_x_date(date_breaks='3 years',date_labels='%Y') +
  labs(title='Mean nicotine concentration by UPC lifecycle and brand',
       subtitle='Equal UPC weight. New: first sale month; continuing: sale in previous month; withdrawn: last sale month.',
       caption='Cohorts can overlap. Last-month observations are right-censored and are not called withdrawn.',
       x=NULL,y='Mean nicotine concentration (mg/mL)') + brand_theme

ggsave(file.path(out_dir,'mean_nicotine_by_brand_upc_cohort.png'),p2,
       width=20,height=figure_height,dpi=160,limitsize=FALSE)

# Figure 3: observed monthly portfolio envelope among active UPCs.
envelope <- upc_month %>% group_by(brand,month) %>%
  summarise(min_mgml=min(nic_mgml),max_mgml=max(nic_mgml),
            n_active_upcs=n(),.groups='drop')
write_csv(envelope,file.path(out_dir,'min_max_nicotine_by_brand_month.csv'))
p3 <- ggplot(envelope,aes(month)) +
  geom_ribbon(aes(ymin=min_mgml,ymax=max_mgml),fill='#9ecae1',alpha=.6) +
  geom_line(aes(y=min_mgml,color='Minimum'),linewidth=.6) +
  geom_line(aes(y=max_mgml,color='Maximum'),linewidth=.6) +
  geom_point(aes(y=min_mgml,color='Minimum'),size=.35) +
  geom_point(aes(y=max_mgml,color='Maximum'),size=.35) +
  facet_wrap(~brand,ncol=4) +
  scale_color_manual(values=c('Minimum'='#2166ac','Maximum'='#b2182b'),name=NULL) +
  scale_x_date(date_breaks='3 years',date_labels='%Y') +
  labs(title='Minimum and maximum nicotine strength offered by brand',
       subtitle='Range among UPCs with positive sales in each month; no sales weighting.',
       x=NULL,y='Nicotine concentration (mg/mL)') + brand_theme

ggsave(file.path(out_dir,'min_max_nicotine_by_brand.png'),p3,
       width=20,height=figure_height,dpi=160,limitsize=FALSE)
cat('Wrote three figures and source tables to',out_dir,'; brands:',length(brand_order),
    'UPCs:',n_distinct(upc_month$upc12),'\n')
