# Marc meeting — date TBD

## Full-state anonymous supply game: converged January benchmark

**Result completed November 25, 2026.** The revised anonymous strategic-firm game converged for one stationary **January 2013 benchmark**. This is a numerical trial, not fitted supply parameters or a historical sequence of monthly equilibria.

- Up to five active firms with 27 public types (three permanent marginal-cost types × three nicotine states × three demand-quality states): **201,376** public configurations and **849,555** occupied state/tagged-type value entries.
- The exact expectation backend was checked against the independent small-game reference, including duplicate types and entry. It sums over successor outcomes; it does not simulate paths or prune probabilities.
- Static Bertrand profits were computed for every state with January market size $M\approx2.037\times10^9$ mL and January fringe mean utility $\delta_F=-7.371012$, both held fixed within this game.
- Trial dynamic parameters: monthly $\beta=0.95^{1/12}\approx0.995735$, operating fixed cost $FC=\$100{,}000$ per month, mean exponential sunk entry cost $\mu_E=\$100{,}000{,}000$, and mean-zero normal net-scrap standard deviation $\sigma_\phi=\$5{,}000{,}000$. These are **trial scales, not revised estimates**.
- Manual fixed-point iteration updated incumbent values, continuation probabilities, and candidate entry probabilities together, with numerical damping $0.5$. It met both stopping criteria at **iteration 4,080**: maximum scaled Bellman residual $9.981780\times10^{-7}<10^{-6}$, and maximum absolute entry/continuation-policy residual $6.356077\times10^{-9}<10^{-7}$.
- Logged per-iteration elapsed times sum to **54 hours 34 minutes across separate sessions**. This total includes unusually long machine pauses; the median update took **14.2 seconds**. The final 80 updates, resumed from the 4,000-iteration checkpoint without changing parameters or damping, took **30.4 minutes**.

The result establishes a numerically converged MPE for this trial environment. It does not establish equilibrium uniqueness, empirical fit, or the planned historical solution for monthly fringe utilities. Historical fitting still requires a strategic-firm/fringe mapping and initial population/type assignments. The planned rule for historical fringe utility is to solve a separate stationary game at each observed monthly $\widehat\delta_{F,t}$, with firms expecting that month's value to persist; those full-size re-solves have not been run.

**Artifacts:** [converged solution](../../output/dynamic_entry_exit/anonymous_exact_trial_2026-11-14/solution.rds), [iteration trace](../../output/dynamic_entry_exit/anonymous_exact_trial_2026-11-14/trace.csv), [exact expectation backend](../../code/5_dynamic_entry_exit/44_exact_anonymous_expectations.cpp), [validation](../../code/5_dynamic_entry_exit/45_validate_exact_anonymous_expectations.R), and [resumable runner](../../code/5_dynamic_entry_exit/46_run_exact_anonymous_trial.R).
