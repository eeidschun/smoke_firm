#include <Rcpp.h>
#include <unordered_map>
#include <vector>
using namespace Rcpp;

// [[Rcpp::plugins(cpp14)]]
// [[Rcpp::export]]
List anon_exact_expectations_cpp(IntegerMatrix slots, NumericMatrix V,
                                 NumericMatrix policy, NumericVector entry,
                                 NumericMatrix P, NumericVector G,
                                 int start_state=1, int end_state=-1) {
  const int N=slots.nrow(), cap=slots.ncol(), K=P.nrow();
  if(V.nrow()!=N || V.ncol()!=K || policy.nrow()!=N || policy.ncol()!=K ||
     P.ncol()!=K || G.size()!=K || entry.size()!=N || K>31 || cap>5)
    stop("Invalid geometry or type dimensions");
  if(end_state<0) end_state=N;
  if(start_state<1 || end_state>N || start_state>end_state) stop("Invalid state range");
  std::unordered_map<unsigned long long,int> lookup;
  lookup.reserve(N*2);
  std::vector<int> count(N);
  for(int s=0;s<N;++s) {
    unsigned long long key=0; int n=0;
    for(int j=0;j<cap;++j) if(slots(s,j)>0) {
      key=(key<<5)|slots(s,j); ++n;
    }
    if(lookup.find(key)!=lookup.end()) stop("Duplicate state");
    lookup[key]=s; count[s]=n;
  }
  auto empty=lookup.find(0);
  if(empty==lookup.end()) stop("Missing empty state");
  IntegerMatrix add(N,K);
  for(int s=0;s<N;++s) if(count[s]<cap) for(int k=1;k<=K;++k) {
    int a[5],n=count[s],j=0;
    while(j<n && slots(s,j)<=k) {a[j]=slots(s,j);++j;}
    a[j]=k;
    for(int m=j;m<n;++m) a[m+1]=slots(s,m);
    unsigned long long key=0;
    for(int m=0;m<=n;++m) key=(key<<5)|a[m];
    auto it=lookup.find(key);
    if(it==lookup.end()) stop("Missing successor state");
    add(s,k-1)=it->second;
  }
  NumericMatrix F(N,K);
  NumericVector FG(N);
  for(int s=0;s<N;++s) if(count[s]<cap) {
    for(int k=0;k<K;++k) {
      double x=V(add(s,k),k);
      FG[s]+=G[k]*x;
      for(int own=0;own<K;++own) if(P(own,k)>0) F(s,own)+=P(own,k)*x;
    }
  }
  std::vector<std::vector<int>> support(K);
  for(int k=0;k<K;++k) for(int l=0;l<K;++l) if(P(k,l)>0) support[k].push_back(l);
  std::vector<int> entrant_support;
  for(int l=0;l<K;++l) if(G[l]>0) entrant_support.push_back(l);
  NumericMatrix C(end_state-start_state+1,K);
  NumericVector B(end_state-start_state+1);
  long long leaves=0;
  for(int s=start_state-1;s<end_state;++s) {
    const int out=s-(start_state-1);
    int n=count[s], st[5];
    for(int j=0;j<n;++j) st[j]=slots(s,j)-1;
    for(int j=0;j<n;++j) {
      if(j>0 && st[j]==st[j-1]) continue;
      std::vector<int> rivals;
      for(int m=0;m<n;++m) if(m!=j) rivals.push_back(st[m]);
      if(n<cap && entry[s]>0) rivals.push_back(-1);
      double ans=0;
      auto recurse=[&](auto&& self,int pos,int base,double w)->void {
        if(pos==(int)rivals.size()) {ans+=w*F(base,st[j]);++leaves;return;}
        int type=rivals[pos];
        if(type<0) {
          double q=entry[s];
          if(q<1) self(self,pos+1,base,w*(1-q));
          if(q>0) for(int k:entrant_support)
            self(self,pos+1,add(base,k),w*q*G[k]);
        } else {
          double q=policy(s,type);
          if(q<1) self(self,pos+1,base,w*(1-q));
          if(q>0) for(int k:support[type])
            self(self,pos+1,add(base,k),w*q*P(type,k));
        }
      };
      recurse(recurse,0,empty->second,1);
      C(out,st[j])=ans;
    }
    if(n<cap) {
      double ans=0;
      auto recurse=[&](auto&& self,int pos,int base,double w)->void {
        if(pos==n) {ans+=w*FG[base];++leaves;return;}
        int type=st[pos]; double q=policy(s,type);
        if(q<1) self(self,pos+1,base,w*(1-q));
        if(q>0) for(int k:support[type])
          self(self,pos+1,add(base,k),w*q*P(type,k));
      };
      recurse(recurse,0,empty->second,1);
      B[out]=ans;
    }
  }
  return List::create(_["continuation_expectation"]=C,_["entry_expectation"]=B,
                      _["leaves"]=static_cast<double>(leaves));
}
