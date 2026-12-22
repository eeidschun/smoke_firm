library(data.table)
source("smoke_firm_dir/code/fxns/1_paths.R")
out <- file.path(PRELIM_DIR,"state_sales_growth")
dir.create(out,showWarnings=FALSE)
# Cache from 16_state_price_tax_diagnostic.R. Known brands, >=3 stores nationally per UPC-month.
# Reuse the state cache only for UPC-months that reconcile to the current panel.
load(panel_path("upc"))
keys <- c("year_month","upc12")
breadth <- as.data.table(readRDS(file.path(SUPPORT_DIR,"upc_month_store_breadth.rds")))
u <- merge(as.data.table(upc_month_t2)[brand!="UNKNOWN",.(year_month,upc12,brand,revenue_real)],
           breadth[n_stores>=3,..keys],by=keys)
stopifnot(!anyDuplicated(u,by=keys))
d <- as.data.table(readRDS(file.path(PRELIM_DIR,"state_price_tax_diagnostic","state_upc_month.rds")))[,
  .(year_month,upc12,STATE,state_revenue)]
missing <- u[!d,on=keys]
if(nrow(missing)){
  parts <- lapply(unique(substr(missing$year_month,1,4)),function(yr){
    message("Recovering state revenue for ",yr)
    path <- list.files(RAW_DIR,paste0("^full_.*7467_",yr,"[.]RData$"),full.names=TRUE)
    stopifnot(length(path)==1)
    e <- new.env()
    load(path,e)
    x <- e$rms_w_attr
    setDT(x)
    wanted <- missing[substr(year_month,1,4)==yr,as.numeric(upc12)]
    x[prod_type=="ec" & units>0 & infl_mult>0 & as.numeric(upc) %in% wanted,
      .(state_revenue=sum(units*price_d_prmult/infl_mult)),
      by=.(year_month,upc12=sprintf("%012.0f",as.numeric(upc)),STATE=sprintf("%02d",as.integer(fips_state_code)))]
  })
  d <- rbind(d,rbindlist(parts)[missing, on=keys,nomatch=0,.(year_month,upc12,STATE,state_revenue)])
}
d <- merge(d,u,by=keys)
check <- d[,.(error=sum(state_revenue)-first(revenue_real)),by=keys]
stopifnot(nrow(check)==nrow(u),max(abs(check$error))<0.01)
d <- d[STATE!="11"]
totals <- d[,.(category=sum(state_revenue)),by=.(year_month,STATE)]
stopifnot(all(totals$category>0))
brands <- c(JUUL="JUUL",VUSE="Vuse",MARKTEN="MarkTen")
states <- c("12"="Florida","08"="Colorado","18"="Indiana")
analyse <- function(id){
  x <- d[brand==id,.(sales=sum(state_revenue)),by=.(year_month,STATE)]
  grid <- CJ(year_month=sort(unique(d$year_month)),STATE=unique(d$STATE))
  a <- merge(merge(grid,totals,all.x=TRUE),x,all.x=TRUE)
  a[is.na(sales),sales:=0]
  setorder(a,STATE,year_month)
  a[,prior:=shift(sales,fill=0),by=STATE]
  first <- min(x$year_month)
  home <- x[year_month==first,unique(STATE)]
  stopifnot(length(home)==1, home %in% names(states))
  z <- a[year_month>=first,.(
    active=sum(sales>0), revenue=sum(sales),
    entrants=sum(sales[prior==0]), exits=sum(prior[sales==0]),
    intensive=sum((sales-prior)[sales>0 & prior>0]),
    first_state_share=100*sales[STATE==home]/category[STATE==home],
    continuing_share=100*sum(sales[prior>0 & sales>0])/sum(category[prior>0 & sales>0])
  ),by=year_month][order(year_month)]
  z[,extensive:=entrants-exits]
  z[,change:=revenue-shift(revenue,fill=0)]
  stopifnot(max(abs(z$change-z$intensive-z$extensive))<1e-4)
  z[, `:=`(brand=brands[[id]],first_state=states[[home]],cum_ext=cumsum(extensive),cum_int=cumsum(intensive))]
  w <- z[1:36]
  k <- which.max(diff(w$active))+1
  print(w[c(k-1,k,36),.(brand,year_month,active,revenue,extensive,intensive,cum_ext,first_state_share)])
  png(file.path(out,paste0(tolower(id),".png")),1800,1440,res=170)
  ink <- "#19344A"; teal <- "#00796B"; orange <- "#C45115"; blue <- "#315DAB"
  par(mfrow=c(3,1),mar=c(1,5,2.1,1.8),oma=c(4.4,0,3.2,0),las=1,
      fg=ink,col.axis=ink,cex=1,mgp=c(2,.6,0))
  panel <- function(vals,title,suffix=""){
    lim <- range(0,vals)
    plot(1:36,rep(0,36),type="n",xlim=c(1,36),ylim=lim,axes=FALSE,xlab="",ylab="")
    ticks <- pretty(lim,4)
    abline(h=ticks,col="#DFE7ED")
    abline(v=k,lty=2,col="#778899")
    axis(2,ticks,paste0(ticks,suffix),tick=FALSE)
    mtext(title,3,adj=0,line=.45,font=2,cex=.94)
  }
  panel(c(w$cum_int,w$cum_ext)/1e6,"Cumulative contribution to real sales growth ($ millions)")
  lines(w$cum_int/1e6,col=teal,lwd=3)
  lines(w$cum_ext/1e6,col=orange,lwd=3)
  legend("topleft",c("Continuing states","State entries minus exits"),col=c(teal,orange),lwd=3,bty="n",cex=.86)
  panel(w$active,"States with recorded sales")
  lines(w$active,type="o",pch=16,cex=.5,col=ink,lwd=2)
  panel(w$first_state_share,paste0("Share of tracked e-cigarette revenue in ",states[[home]]," (first observed state)"),"%")
  lines(w$first_state_share,type="o",pch=16,cex=.5,col=blue,lwd=2.5)
  ix <- c(seq(1,31,5),36)
  dates <- as.Date(paste0(w$year_month,"-01"))
  axis(1,ix,format(dates[ix],"%b %Y"),tick=FALSE,cex.axis=.86)
  mtext(paste0(brands[[id]],"   |   First 36 months of tracked sales"),3,outer=TRUE,line=1,adj=.07,font=2,cex=1.4)
  mtext(sprintf("Dashed line marks the largest expansion, from %d to %d states in %s.",w$active[k-1],w$active[k],format(dates[k],"%B %Y")),1,line=2.4,adj=0,cex=.85)
  mtext("Nielsen RMS  /  Excludes D.C. and unknown brands  /  Minimum 3 stores nationwide per UPC-month",1,line=3.65,adj=0,cex=.77)
  dev.off()
  z
}
results <- rbindlist(lapply(names(brands),analyse))
fwrite(results,file.path(out,"monthly.csv"))
