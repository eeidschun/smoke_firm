# Preliminary demand estimates

Both specifications use the same 7% incumbent sample, unweighted representative price, and geographic tax instrument.
They differ only in the national versus geographic all-brand count. Both regressors are jointly instrumented.
An intercept is included; no fixed effects or regression weights. Standard errors cluster by month (132 clusters).
These errors allow dependence within a month, not across months. No causal-validity conclusion follows from first-stage significance.

| Specification | Parameter | Estimate | Clustered SE | 95% CI |
|---|---|---:|---:|---|
| national_count | intercept | -1.98465 | 2.11708 | [-6.17274, 2.20345] |
| national_count | alpha | 0.12735 | 0.12318 | [-0.11632, 0.37102] |
| national_count | sigma | 3.06711 | 0.69885 | [1.68461, 4.44961] |
| national_count | beta_a | 0.01158 | 0.00908 | [-0.00639, 0.02955] |
| geographic_count | intercept | -1.93339 | 2.16746 | [-6.22115, 2.35437] |
| geographic_count | alpha | 0.12393 | 0.12239 | [-0.11819, 0.36604] |
| geographic_count | sigma | 3.09698 | 0.72129 | [1.67008, 4.52387] |
| geographic_count | beta_a | 0.01090 | 0.00937 | [-0.00764, 0.02943] |

Alpha is the negative of the estimated price coefficient; the model uses -alpha * price.
The intercept is estimated separately; xi_hat is y minus the intercept and all structural regressors evaluated at observed values.

## Model restrictions

- national_count: alpha > 0: TRUE; 0 <= sigma < 1: FALSE. Eligible for cost recovery on these checks: FALSE.
- geographic_count: alpha > 0: TRUE; 0 <= sigma < 1: FALSE. Eligible for cost recovery on these checks: FALSE.

Out-of-range estimates are retained and flagged, never clipped. No marginal-cost recovery or dynamic estimation is run.

## First-stage joint excluded-instrument tests

| Specification | Outcome | IID F | Month-clustered F | Partial R2 |
|---|---|---:|---:|---:|
| national_count | p_it | 29.260 | 50.551 | 0.1005 |
| national_count | ln_s_i_g | 7.010 | 31.353 | 0.0261 |
| geographic_count | p_it | 30.191 | 50.131 | 0.1033 |
| geographic_count | ln_s_i_g | 6.854 | 31.140 | 0.0255 |

The CSV additionally reports incremental tax and count tests. These are not conditional weak-identification tests for the two-endogenous-variable system.

- national_count Kleibergen-Paap diagnostic: Unavailable: requires numeric/complex matrix/vector arguments
- geographic_count Kleibergen-Paap diagnostic: Unavailable: requires numeric/complex matrix/vector arguments

The system is exactly identified, so there is no overidentification test. Exclusion remains an assumption.

## Residual diagnostics

See residuals_over_time.png and residual_summary_by_firm.csv / residual_summary_by_year.csv for trends and outliers.
The sample changes composition over time; annual residual averages also reflect that composition.
In the initial runs, firm residual paths show persistent differences and substantial time movement; they are not featureless noise.

## Verification

The estimator checks share identities, duplicate keys, finite inputs, common sample size, rank, structural residual reconstruction,
and agreement with an independent QR 2SLS solution and month-clustered sandwich covariance.

Implementation reference: https://lrberge.github.io/fixest/reference/feols.html
Diagnostic reference: https://lrberge.github.io/fixest/reference/fitstat.html
