source('smoke_firm_dir/code/fxns/1_paths.R')
source(file.path(CODE_DIR,'5_dynamic_entry_exit/20_dynamic_solver_functions.R'))
source(file.path(CODE_DIR,'5_dynamic_entry_exit/32_anonymous_model_functions.R'))
source(file.path(CODE_DIR,'5_dynamic_entry_exit/35_anonymous_equilibrium_functions.R'))
Rcpp::sourceCpp(file.path(CODE_DIR,'5_dynamic_entry_exit/44_exact_anonymous_expectations.cpp'))
args<-commandArgs(TRUE)
max_iter<-as.integer(sub('^--max-iter=','',args[grepl('^--max-iter=',args)][1]))
if(is.na(max_iter)) max_iter<-4000L
stopifnot(max_iter>=1L)
out<-file.path(OUT_DIR,'dynamic_entry_exit/anonymous_exact_trial_2026-11-14')
dir.create(out,recursive=TRUE,showWarnings=FALSE)
source_file<-file.path(OUT_DIR,'dynamic_entry_exit/anonymous_full_trial_two_hour_2026-11-12/static_payoffs.rds')
x<-readRDS(source_file);settings<-x$settings
g<-anon_game(x$types,5L)
N<-length(g$states);K<-g$n_types
stopifnot(N==201376L,K==27L,identical(dim(x$profits),dim(g$present)),
          sum(g$present)==849555L)
slots<-matrix(0L,N,5L)
for(s in seq_len(N)) if(length(g$states[[s]])) slots[s,seq_along(g$states[[s]])]<-g$states[[s]]
active<-g$present;eligible<-g$active_count<5L
checkpoint_file<-file.path(out,'checkpoint.rds')
trace_file<-file.path(out,'trace.csv')
if(file.exists(checkpoint_file)) {
 ck<-readRDS(checkpoint_file)
 stopifnot(identical(ck$source_md5,unname(tools::md5sum(source_file))),
           identical(ck$settings,settings),identical(dim(ck$V),dim(x$profits)))
 V<-ck$V;p<-ck$policy;e<-ck$entry_policy;first<-ck$iteration+1L
 trace<-read.csv(trace_file)
 stopifnot(nrow(trace)==ck$iteration)
} else {
 V<-matrix(0,N,K);p<-matrix(0,N,K);p[active]<-.8
 e<-ifelse(eligible,.1,0);first<-1L
 trace<-data.frame(iteration=integer(),bellman=numeric(),policy=numeric(),seconds=numeric(),leaves=numeric())
}
cat('Starting at iteration',first,'states',N,'tagged',sum(active),'\n');flush.console()
if(first>max_iter) stop('Checkpoint already reached requested max iteration')
for(it in seq.int(first,max_iter)) {
 t0<-proc.time()[3]
 C<-matrix(0,N,K);B<-numeric(N);leaves<-0
 if(any(V!=0)) for(start in seq.int(1L,N,by=10000L)) {
  end<-min(N,start+9999L)
  z<-anon_exact_expectations_cpp(slots,V,p,e,x$types$P,x$types$G,start,end)
  C[start:end,]<-z$continuation_expectation;B[start:end]<-z$entry_expectation
  leaves<-leaves+z$leaves
  cat('iteration',it,'completed states',end,'elapsed',round(proc.time()[3]-t0,2),'\n');flush.console()
 }
 C<-settings$beta*C;B<-settings$beta*B
 nv<-matrix(0,N,K);nv[active]<-x$profits[active]-settings$FC+normal_expected_max(C[active],settings$sigma_S)
 np<-matrix(0,N,K);np[active]<-pnorm(C[active]/settings$sigma_S)
 ne<-numeric(N);ne[eligible]<- -expm1(-pmax(B[eligible],0)/settings$mu_E)
 vr<-max(abs(nv[active]-V[active])/pmax(1,abs(V[active]),abs(nv[active])))
 pr<-max(abs(np[active]-p[active]),abs(ne[eligible]-e[eligible]))
 trace<-rbind(trace,data.frame(iteration=it,bellman=vr,policy=pr,
                              seconds=unname(proc.time()[3]-t0),leaves=leaves))
 write.csv(trace,trace_file,row.names=FALSE)
 cat('COMPLETED',it,'Bellman',format(vr,digits=8),'policy',format(pr,digits=8),
     'seconds',round(trace$seconds[nrow(trace)],2),'\n');flush.console()
 converged<-vr<settings$value_tol && pr<settings$policy_tol
 if(!converged) {
  V<-(1-settings$damping)*V+settings$damping*nv
  p<-(1-settings$damping)*p+settings$damping*np
  e<-(1-settings$damping)*e+settings$damping*ne
 }
 ck<-list(iteration=it,V=V,policy=p,entry_policy=e,
          residuals=c(bellman=vr,policy=pr),converged=converged,
          source_md5=unname(tools::md5sum(source_file)),settings=settings,
          backend='44_exact_anonymous_expectations.cpp')
 tmp<-paste0(checkpoint_file,'.tmp');saveRDS(ck,tmp);stopifnot(file.rename(tmp,checkpoint_file))
 if(converged) {saveRDS(ck,file.path(out,'solution.rds'));break}
}
