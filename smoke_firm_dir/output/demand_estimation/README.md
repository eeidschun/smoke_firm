# Preliminary demand estimates

Both specifications use the same 7% incumbent sample, unweighted representative price, and geographic tax instrument.
They differ only in the national versus geographic all-brand count. Both regressors are jointly instrumented.
An intercept is included; no fixed effects or regression weights. Standard errors cluster by month (132 clusters).
These errors allow dependence within a month, not across months. No causal-validity conclusion follows from first-stage significance.

| Specification | Parameter | Estimate | Clustered SE | 95% CI |
|---|---|---:|---:|---|
| national_count | intercept | 1.48238 | 4.21701 | [-6.85987, 9.82462] |
| national_count | alpha | 0.28710 | 0.19281 | [-0.09432, 0.66852] |
| national_count | sigma | 4.07647 | 1.38900 | [1.32871, 6.82424] |
| national_count | beta_a | -0.00992 | 0.02147 | [-0.05240, 0.03255] |
| geographic_count | intercept | 1.75046 | 4.49703 | [-7.14575, 10.64666] |
| geographic_count | alpha | 0.28853 | 0.19877 | [-0.10468, 0.68173] |
| geographic_count | sigma | 4.18791 | 1.49448 | [1.23147, 7.14435] |
| geographic_count | beta_a | -0.01214 | 0.02331 | [-0.05824, 0.03397] |

Alpha is the negative of the estimated price coefficient; the model uses -alpha * price.
The intercept is estimated separately; xi_hat is y minus the intercept and all structural regressors evaluated at observed values.

## Model restrictions

- national_count: alpha > 0: TRUE; 0 <= sigma < 1: FALSE. Eligible for cost recovery on these checks: FALSE.
- geographic_count: alpha > 0: TRUE; 0 <= sigma < 1: FALSE. Eligible for cost recovery on these checks: FALSE.

Out-of-range estimates are retained and flagged, never clipped. No marginal-cost recovery or dynamic estimation is run.

## First-stage joint excluded-instrument tests

| Specification | Outcome | IID F | Month-clustered F | Partial R2 |
|---|---|---:|---:|---:|
| national_count | p_it | 38.735 | 48.484 | 0.1288 |
| national_count | ln_s_i_g | 4.328 | 37.035 | 0.0162 |
| geographic_count | p_it | 39.559 | 48.688 | 0.1312 |
| geographic_count | ln_s_i_g | 4.153 | 36.206 | 0.0156 |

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
