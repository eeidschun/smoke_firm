source('smoke_firm_dir/code/fxns/1_paths.R')
source(file.path(CODE_DIR,'5_dynamic_entry_exit/20_dynamic_solver_functions.R'))
source(file.path(CODE_DIR,'5_dynamic_entry_exit/32_anonymous_model_functions.R'))
source(file.path(CODE_DIR,'5_dynamic_entry_exit/35_anonymous_equilibrium_functions.R'))
Rcpp::sourceCpp(file.path(CODE_DIR,'5_dynamic_entry_exit/44_exact_anonymous_expectations.cpp'))
set.seed(26)
for(K in c(1L,2L,3L)) for(cap in 1:4) {
 P<-matrix(runif(K*K),K,K);P<-P/rowSums(P)
 G<-runif(K);G<-G/sum(G)
 t<-list(grid=data.frame(type=seq_len(K)),P=P,G=G)
 g<-anon_game(t,as.integer(cap));N<-length(g$states)
 slots<-matrix(0L,N,cap)
 for(s in seq_len(N)) if(length(g$states[[s]])) slots[s,seq_along(g$states[[s]])]<-g$states[[s]]
 V<-matrix(rnorm(N*K),N,K);p<-matrix(runif(N*K),N,K)
 e<-runif(N);e[g$active_count==cap]<-0
 if(K==3L && cap==4L) {
  p[seq(1L,N,by=2L),]<-0
  p[seq(2L,N,by=2L),]<-1
  e[seq(1L,N,by=2L)]<-0
  even<-seq(2L,N,by=2L);e[even[g$active_count[even]<cap]]<-1
 }
 a<-anon_exact_expectations_cpp(slots,V,p,e,P,G)
 cut<-max(1L,N%/%2L)
 z<-anon_exact_expectations_cpp(slots,V,p,e,P,G,cut,N)
 stopifnot(isTRUE(all.equal(z$continuation_expectation,a$continuation_expectation[cut:N,,drop=FALSE],tolerance=1e-12)),
           isTRUE(all.equal(z$entry_expectation,a$entry_expectation[cut:N],tolerance=1e-12)))
 for(s in seq_len(N)) {
  st<-g$states[[s]]
  for(k in unique(st)) {
   rivals<-st[-match(k,st)]
   ref<-anon_tagged_expectation(V,g,rivals,P[k,],p[s,rivals],if(length(st)<cap)e[s] else 0)
   stopifnot(abs(a$continuation_expectation[s,k]-ref)<1e-10)
  }
  if(length(st)<cap) {
   ref<-anon_tagged_expectation(V,g,st,G,p[s,st],0)
   stopifnot(abs(a$entry_expectation[s]-ref)<1e-10)
  }
 }
 cat('PASS exact reference',K,'types',cap,'cap\n')
}
# Check the empirical 27-type transition sparsity and duplicate-type geometry.
x<-readRDS('smoke_firm_dir/output/dynamic_entry_exit/anonymous_full_trial_two_hour_2026-11-12/static_payoffs.rds')
g<-anon_game(x$types,2L);N<-length(g$states);K<-g$n_types
slots<-matrix(0L,N,2L)
for(s in seq_len(N)) if(length(g$states[[s]])) slots[s,seq_along(g$states[[s]])]<-g$states[[s]]
V<-matrix(rnorm(N*K),N,K);p<-matrix(runif(N*K),N,K);e<-runif(N);e[g$active_count==2]<-0
a<-anon_exact_expectations_cpp(slots,V,p,e,x$types$P,x$types$G)
for(s in seq_len(N)) {
 st<-g$states[[s]]
 for(k in unique(st)) {
  rivals<-st[-match(k,st)]
  ref<-anon_tagged_expectation(V,g,rivals,x$types$P[k,],p[s,rivals],if(length(st)<2)e[s] else 0)
  stopifnot(abs(a$continuation_expectation[s,k]-ref)<1e-10)
 }
 if(length(st)<2) stopifnot(abs(a$entry_expectation[s]-anon_tagged_expectation(V,g,st,x$types$G,p[s,st],0))<1e-10)
}
cat('PASS empirical 27-type cap-two reference\n')
