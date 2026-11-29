# Prospectus handoff: demand, pricing, and anonymous dynamic supply model

**Prepared November 15, 2026.** This describes the currently approved *model specification*, not a completed estimate or a converged equilibrium. It supersedes the named BLU/MISTIC/NJOY/JUUL/VUSE dynamic roster shown at the November 10 meeting. The [November 13 solver handoff](handoff_codex_resume_2026-11-13.md) records the revised decisions and computational history; the [November 10 discussion](../meetings/marc_mtg_2026-11-10_transcription_notes.md) records Marc's questions. This note concentrates on economic assumptions and equations. Empirical construction and identification details are outside its scope.

## 1. Economic environment and demand

Time is monthly. A consumer chooses among the currently active strategic firms, one aggregate fringe alternative $F$, and an outside option $0$. All e-cigarette alternatives belong to one nested-logit nest $g$; the outside option is outside that nest. Normalize outside mean utility to zero. For strategic firm $i$ in month $t$,

$$
\delta_{it}=c+\alpha p_{it}+\beta_a a_{it}+\xi_{it},
\qquad \alpha<0,\quad 0\leq\sigma<1.
$$

$p$ is the price per unit of liquid, $a$ is delivered nicotine concentration, $\xi$ is a product-level demand component unobserved by the econometrician but public to firms in the supply game, $c$ is a common intercept, and $\sigma$ governs within-nest substitution. These coefficients are carried into supply from a **provisional** demand specification; the prospectus should not describe them as final or fully validated. The fringe is represented by its *total* mean utility $\delta_{F,t}$, which bundles its price, nicotine, and residual quality. The model does not separately optimize or forecast those components.

For a given active set $I_t$, define

$$
D_t=\sum_{j\in I_t\cup\{F\}}\exp\!\left(\frac{\delta_{jt}}{1-\sigma}\right),
\qquad s_{j\mid g,t}=\frac{\exp(\delta_{jt}/(1-\sigma))}{D_t},
$$
$$
s_{g,t}=\frac{D_t^{1-\sigma}}{1+D_t^{1-\sigma}},
\qquad s_{jt}=s_{j\mid g,t}s_{g,t},
\qquad s_{0t}=1-s_{g,t}.
$$

The corresponding demand inversion is

$$
\log(s_{it}/s_{0t})
=c+\alpha p_{it}+\beta_a a_{it}
+\sigma\log(s_{it}/s_{g,t})+\xi_{it}.
$$

The fringe is a passive differentiated alternative: its share responds to strategic firms' prices and participation through these share equations, but it has no price best response, exit decision, or Bellman equation. The outside option remains distinct from the fringe.

### Fringe beliefs and market size

For a stationary game, hold market size $M$ and fringe mean utility $\delta_F$ fixed. The current full-state computational trial uses January 2013 values for both. For historical application, the approved rule is to use the **current month's** fringe utility and solve a separate stationary infinite-horizon game as though that value will persist forever. When fringe utility changes next month, firms revise their beliefs; they did not anticipate that change in the previous month's game. This is a maintained forecasting rule, not a stochastic transition law for the fringe. A new $\delta_F$ requires new current profits **and** new continuation values and policies. Market size remains fixed at its January 2013 level; a time-varying market-size process has not been adopted.

## 2. Static price competition and operating profits

At each public industry state, active strategic firms simultaneously choose prices in a differentiated-products Bertrand game. Firm $i$ takes other strategic prices and $\delta_F$ as given. Its variable profit is

$$
R_i(S;p)=(p_i-mc_i)M s_i(S;p).
$$

$mc_i$ is firm-specific constant marginal cost per unit of liquid. The common monthly fixed operating cost $FC$ is paid if the firm operates; it does not enter the price first-order condition. Define

$$
A_i(p)=\frac{1-\sigma s_{i\mid g}(p)}{1-\sigma}-s_i(p),
\qquad \frac{\partial s_i}{\partial p_i}=\alpha s_i A_i(p).
$$

The interior best-response condition is

$$
0=s_i+(p_i-mc_i)\frac{\partial s_i}{\partial p_i}
\quad\Longleftrightarrow\quad
1+\alpha(p_i-mc_i)A_i(p)=0,
$$

or $p_i=mc_i-1/[\alpha A_i(p)]$. Simultaneously solving these conditions gives prices $p^*(S)$ and variable profits $R_i(S)=R_i(S;p^*(S))$. The dynamic current-period payoff before the exit decision is $R_i(S)-FC$. The numerical pricing fixed point is a method for solving this Bertrand game; its damping is not an additional economic assumption.

## 3. Public state and permanent firm types

There can be at most **five active strategic firms**. Strategic status lasts from entry until permanent endogenous exit. A firm does not fall into the fringe when its share declines, and a fringe firm is not promoted into a strategic slot. Exited identities never return. A new entrant is genuinely new, with its own lifetime identity in simulations. Equilibrium values do not depend on a permanent brand name.

An active firm's public type is $k=(m,a,x)$: one of three marginal-cost types $m$, three nicotine states $a$, and three demand-quality states $x=\xi$. Thus there are **27 active types**. The public industry state $S$ is an **unordered multiset** of at most five types. It retains multiplicity: two firms with the same type are two competitors with separate private draws, although they have symmetric policies. The full state space has **201,376** configurations. $V_k(S)$ is the value of **one tagged firm** of type $k$ in a state containing it, not the aggregate value of all firms of that type.

The current cost-type support is approximately $\{2.467,3.490,6.139\}$ real dollars per mL, with entrant probabilities $\{1/3,1/3,1/3\}$. These discrete values represent permanent firm heterogeneity; the precise support and probabilities are provisional inputs to the economic model, not an implication of MPE theory.

Marginal cost is drawn after a candidate commits to entry, then revealed publicly and fixed for that firm's lifetime. Current incumbents and rivals know existing firms' costs; they integrate over the cost of a future entrant, not over existing known costs. Nicotine and $\xi$ evolve exogenously by independent Markov kernels:

$$
P(k'\mid k)=\mathbf 1\{m'=m\}P_a(a'\mid a)P_\xi(x'\mid x).
$$

Continuing firms' type transitions are independent conditional on the current state. Entrant initial cost, nicotine, and $\xi$ are drawn after commitment from an initial distribution $G$; the current computational trial factors that distribution into independent marginals. The *independence of initial draws* is a provisional trial choice rather than a final empirical decision. Nicotine and $\xi$ are **not choices** in this baseline. There is no learning by doing, endogenous nicotine investment, firm-specific fixed cost, cost trend, or endogenous FDA mechanism.

## 4. Monthly timing and information

1. At the month boundary, any entrant committed in the prior month becomes active. The public state $S_t$ is observed. Only if $|S_t|<5$ does one fresh candidate appear. There is no candidate when five firms are active, even if one of those firms will exit later in the month.
2. Active firms observe their public types and play the static price game. They sell, earn variable profit, and pay $FC$.
3. Each incumbent observes its own private net-scrap draw $z_i\sim N(0,\sigma_S^2)$ and chooses exit or continuation. The candidate observes its own private sunk entry cost $K\sim\operatorname{Exponential}(\text{mean }\mu_E)$ and chooses whether to commit. Entry and incumbent exit choices are **simultaneous**: neither side observes the others' realized choices before acting. Private draws are independent across firms and over time, conditional on the public state.
4. Exiting incumbents receive their scrap realization and disappear permanently. Continuing incumbents draw next-period nicotine and $\xi$ while keeping cost fixed. A committed entrant pays $K$ in $t$, draws its initial type after commitment, and first operates in $t+1$. If the candidate declines, it disappears with **zero waiting value**. A fresh candidate may appear in a later eligible month.

The entry rule permits at most one new entrant per month. In particular, a month beginning with five firms has no candidate; if an incumbent exits, a candidate may appear next month and, if it commits, first operate the month after that. There is no pool or queue of waiting prospective entrants.

## 5. Markov perfect equilibrium equations

Let $q_k(S)$ be the probability that a type-$k$ incumbent continues after its private scrap draw, and $e(S)$ the probability an eligible candidate enters. Both are functions of the current public state. Rival decisions are independent conditional on $S$ because their private draws are independent. Let $\beta=0.95^{1/12}\approx0.995735$ be the **monthly** discount factor. The 0.95 figure is annual, not monthly.

Conditional on tagged incumbent $i$ continuing, define its discounted continuation value

$$
C_i(S)=\beta\,\mathbb E\!\left[V_{k_i'}(S')\mid S,
\ i\text{ continues};\ q_{-i}(S),e(S),P,G\right].
$$

The expectation integrates rivals' simultaneous exit choices, an eligible candidate's entry decision, and the next types of all continuing firms and any committed entrant. The tagged firm is removed **once** from the rival multiset; another identical-type firm remains a rival. At $|S|=5$, $e(S)=0$.

Because exit pays private net scrap $z_i$ and continuation pays $C_i(S)$, the pre-scrap incumbent value and policy satisfy

$$
V_{k_i}(S)=R_i(S)-FC+\mathbb E_{z_i}\max\{z_i,C_i(S)\},
\qquad q_{k_i}(S)=\Pr[z_i\le C_i(S)]
=\Phi\!\left(\frac{C_i(S)}{\sigma_S}\right).
$$

For mean-zero normal scrap, the expectation used in the solver is

$$
\mathbb E\max\{z_i,C\}
=C\Phi(C/\sigma_S)+\sigma_S\phi(C/\sigma_S).
$$

An eligible candidate commits without knowing its future type. Its gross discounted entry value is

$$
B(S)=\beta\,\mathbb E\!\left[V_{k_E}(S')\mid
S,\ \text{candidate commits};\ q(S),G,P\right].
$$

The candidate pays $K$ now and receives no current operating profit. Since declining yields zero, it enters iff $K\le B(S)$. With $D(S)=\max\{B(S),0\}$,

$$
e(S)=1-\exp[-D(S)/\mu_E],
\qquad \mathbb E_K\max\{B(S)-K,0\}
=D(S)-\mu_E\bigl[1-\exp(-D(S)/\mu_E)\bigr].
$$

The candidate option value is not an incumbent's value and does not create a waiting state. An MPE is a set of static prices, incumbent values, and state-dependent continuation and entry policies satisfying all of these equations simultaneously. Private shocks are integrated out of the public-state value functions.

## 6. What the current numerical exercise establishes

The full January-benchmark trial keeps the approved 27-type, five-firm structure and exact transition expectations. It uses **trial payoff scales**, not fitted structural estimates: $FC=100{,}000$ per month, $\mu_E=100{,}000{,}000$, and $\sigma_S=5{,}000{,}000$. The solver starts with $V=0$, $q=0.8$ for incumbents, and $e=0.1$ in eligible states. Each iteration computes the Bellman and policy updates, checks the largest discrepancies, then damps the next guesses halfway toward the updates. Damping $0.5$ changes the numerical path, not the equilibrium equations.

The new exact expectation backend allows full-state updates to finish in roughly tens of seconds rather than stalling during the first update. The [live trace](../../output/dynamic_entry_exit/anonymous_exact_trial_2026-11-14/trace.csv) and checkpoint give the current iteration and residuals. The solve remains **in progress** as of this document; no converged revised-model MPE or historical monthly sequence should be claimed without checking the saved status. The January trial does not itself implement the intended month-by-month fringe re-solves.

## 7. Open economic questions for the prospectus

These are substantive limitations or proposed extensions, not assumptions already embedded in the revised baseline.

**Negative recovered marginal costs.** Some historically recovered month-level costs were negative under the provisional demand and pricing inversion. The current three cost-type support points are positive; flooring firm-level median costs at zero changes none of those medians. This does **not** resolve the negative month-level values or establish that true production costs are negative. Their interpretation and sensitivity to demand specification, price aggregation, and the maintained Bertrand model remain open. Do not present the zero floor as an economic explanation. Current entrants draw a permanent cost type; a new entrant's cost does not improve with experience. Marc distinguished a possible exogenous cost trend from learning by doing, and neither was adopted.

**Fringe competition and market size.** The aggregate fringe has a responsive share but no price best response. Its price and quality are bundled in total $\delta_F$ within supply. The historical permanent-current-value forecast is an approximation; it is not rational expectations over a modeled fringe process. Profit levels can be sensitive to $\delta_F$ and $M$. Time-varying $M$, a strategic fringe, or a fringe transition law are potential extensions, not current mechanisms.

**Demand uncertainty and validation.** The demand specification is provisional. A negative price coefficient and $0<\sigma<1$ at the point estimate do not settle instrument exclusion, the previously observed negative conditional tax–price relationship, the uncertainty around $\sigma$, or the market-size definition. These affect recovered costs, static profits, and dynamic values. They are reasons to present sensitivity and identification questions clearly, not reasons to silently alter the model during the computational solve.

**Entry, exit, and payoff distributions.** One candidate per eligible month and a five-firm cap rule out simultaneous multiple entrants. Exponential sunk costs and normal net scrap are tractable maintained distributions; Marc did not select them as final. Mean-zero scrap still allows negative realizations, interpretable as costly shutdown. Common fixed operating cost and permanent cost types are restrictions. The revised anonymous entry model replaces the named potential-entrant roster discussed on November 10; it does not yet resolve how historical firms are mapped to strategic versus fringe status or how initial active types are assigned for a historical simulation.

**Nicotine, demand quality, and FDA questions.** Nicotine $a$ and demand quality $\xi$ are exogenous states here. The baseline therefore cannot answer how firms would choose nicotine in response to FDA policy. Marc emphasized making nicotine endogenous and asked whether policy affects $a$, $\xi$, or both. A policy-induced change in $\xi$ might raise or lower incentives to invest in $a$; the sign is an open equilibrium question. A prospectus can motivate an extension with nicotine choice or investment, adjustment costs, and a specified regulatory channel, while labeling that extension as future work rather than a feature of the current solved model.

**Economic diagnostics.** Numerical convergence, when achieved, will establish internal fixed-point consistency under maintained inputs. It will not by itself validate cost recovery or the assumptions above. Inspect value functions, entry and exit probabilities, and comparative responses to costs, quality, fringe utility, and payoffs before using the model for policy claims.
