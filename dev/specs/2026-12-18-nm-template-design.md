# Non-linear model template: `nm`, and its `migrate_job()` converter

**Date:** 2026-12-18
**Status:** Approved by John Ehrlinger, 2026-12-19. §10.2 is answered from the macro source; the census
(§10.1) is still open and fixes the converter's scope only, so the template and engine (§12 steps 2 and 3) can
start without it.
**Parent:** `2026-08-29-template-conversion-roadmap-design.md`, the `nm` row of the models family
(batch 6, `queued`, 121 SAS jobs by prefix). Follows the `mm` design
(`2026-11-12-mm-template-design.md`) and the `mm` converter (`2026-12-03-mm-converter-design.md`), and
repeats them only where `nm` differs.

**Target version:** hvtiRtemplates 1.7.9, or a later 1.7.x patch (John Ehrlinger, 2026-12-18). Patch bumps
only; the minor digit does not move for this work.

## 1. Objective

Ship one template, `inst/templates/30_analyses/nm.qmd`, that fits the HVTI repeated-measures ordinal
"multiphase prevalence" model that SAS jobs fit with `PROC NLMIXED ... general(ll)`, and saves predicted
grade probabilities over time for the downstream `np` plot. Add an `nm` converter to `migrate_job()` that
fills the choices a job states exactly and leaves the rest as `EDIT:` markers.

The first cut covers the one shape seen so far (§2). Whether `nm` needs qualifiers waits for the census
(§10.1): the `nm` prefix may also hold `PROC NLIN` or other `NLMIXED` likelihoods.

## 2. Evidence

The study that asked for this check is not named here: the repository is public, and its results are
unpublished. The paths, file names and estimates are in the requesting session's notes, not in this spec.

### 2.1 The requesting study's jobs

Six SAS programs, all variants of one program with different covariates or cohorts. Each has two steps,
each inside its own macro:

| step | random effect | phase shape | purpose |
|---|---|---|---|
| selection | none (the `RANDOM` statement is commented out) | estimated in three programs (`thalf1l`, `nu1` in `PARMS`), fixed in three | find the shape and the covariates |
| final | `random u ~ normal(0, exp(2*logsigu)) subject=<id>` | fixed at the selection step's values, as programming statements | the reported model |

In one program the call to the final step is commented out, so only the selection step ran. The same
program's final step has a `;` inside its `PARMS` list. Both are converter hazards (§8.4).

A late phase (`_complet=1`) appears in four of the six programs, always commented out, with its half-life
a linear predictor in its own covariates: `thalf2 = exp(l0 + l1*x1 + ...)`. No program has a constant phase
or a live late phase.

### 2.2 The reference refit

An R refit of one final step by direct likelihood (written 2026-12-18, rendered on lri the same day) read
the same rows as SAS: the row and subject counts matched the `.lst` exactly.

- **Shape.** With `g1` taken as each of `TemporalHazard::hzr_decompos()`'s shape outputs (it returns four:
  `G`, `g`, `h` and `log_surv`), -2 log L against SAS's:

  | `g1` | -2 log L minus SAS's |
  |---|---|
  | **`g`, density** | **-0.44** |
  | `h`, hazard | +10.1 |
  | `G`, CDF | +896 |

- **Estimates** with `g`: every one within 0.017 (absolute) of SAS, at most 0.5% of the parameter's
  size where it is not near zero, and every SE within 0.007.
- **Quadrature.** The refit used 61 fixed Gauss-Hermite points. At the same estimates, 121 points moved
  -2 log L by 0.077, against the refit's own target of well under 0.01. The random-intercept SD is large
  enough that fixed points centered at zero under-sample each patient's mode. §4 takes adaptive
  quadrature from this.
- **The 0.44 gap is unexplained.** SAS used adaptive quadrature with the point count its `.lst` reports;
  the refit used 61 fixed points and floors cell probabilities differently (§4). Which of these accounts for
  the gap is to be found before any -2 log L tolerance is set (§11.1).

So, by fit, **`_hazard` with `_complet=0` is the density `g`**. §10.2 asks for the one-line confirmation
from the macro's source.

## 3. The model family

Grade `Y` in `0..K` at each visit (`K + 1` levels, `K` cut-points), cumulative logit, patient random
intercept `u`:

```
P(Y <= k) = c_k / (1 + c_k),   k = 0..K-1;   P(Y <= K) = 1
c_k       = eta * exp(a0 + a1 + ... + ak)            a1..a(K-1) > 0  (BOUNDS)
eta       = exp(u) * exp(e0 + x'e) * g1(t)          u ~ N(0, exp(logsigu)^2)
g1(t)     = %decompos(_complet=0, _time=t, _thalf=exp(thalf1l), _nu=nu1, _m=m1)
```

So a job with grades 0 to 3 has `a0`, `a1`, `a2`. On the logit scale:

```
logit P(Y <= k) = theta_k + x'e + log g1(t) + u,     theta_k = a0 + e0 + a1 + ... + ak
```

Three facts follow, and the template is built on them.

1. **Fixed shape is a cumulative-logit mixed model with an offset.** With `thalf1l`, `nu1`, `m1` fixed,
   `log g1(t)` is a known offset and the model is an ordinary proportional-odds random-intercept model.
2. **Estimated shape puts the shape inside the likelihood.** `thalf1l` and `nu1` (and `m1` if freed) enter
   only through `log g1(t)`, non-linearly, which no packaged ordinal mixed model fits.
3. **`a0` and `e0` are aliased.** Only `theta_0 = a0 + e0` is identified; SAS reports their correlation as
   1.0000 in every `.lst` read. The template estimates `theta_0`, reports it, and never reports `a0` or
   `e0` alone.

**Sign:** a positive `e_j` raises `P(Y <= k)`, so **a positive coefficient means less of the outcome**. That
is the opposite of `ordinal::clm`'s and `MASS::polr`'s convention, and the report says so above the
estimates.

A late phase multiplies `eta` by `g2(t)` with `thalf2 = exp(l0 + z'l)`, so its covariates change the shape,
not the level. That is outside the first cut (§7) until the census shows a live one.

## 4. Engine

The template's own likelihood, minimized with `stats::nlminb()`, with the Hessian from `stats::optimHess()`.
No new dependency: TemporalHazard, already in `Imports`, gives `hzr_decompos()`.

- **Which shapes:** `hzr_decompos()` agrees with the SAS macro's `capgt` and `gt` to 1e-8 in every case the
  macro defines except Case 3 (`m > 0`, `nu < 0`) with `m != 1`, where the two use different scalings (§10.2).
  The first cut fits only the shapes where they agree: the template stops on a Case 3 shape with `m != 1`,
  and on a shape the macro leaves undefined (`nu = 0` with `m >= 0`, or `m < 0` with `nu < 0`). With the
  shape estimated, the case is fixed by the starts and the fit stays inside it:
  - a free `nu` or `m` keeps the sign of its start (estimated on the log scale of its absolute value), so
    the fit never crosses into another case;
  - a parameter whose start is 0 selects a limiting case and is fixed; asking to estimate it is refused;
  - in Case 3, `m` must be fixed at exactly 1; asking to estimate it is refused even when it starts at 1,
    because any trial step off 1 leaves the shapes where the two scalings agree. `nu` and `thalf` may be free.

- **Parameters on the fitting scale:** `theta_0`, then `log a_k` for k = 1..K-1 (so `a_k > 0` needs no
  bounds), `e`, `logsigu`, and, when estimated, `thalf1l`, `nu1`, `m1`. Reported on SAS's scale with
  delta-method SEs. The table matches the `.lst` row for row except at `a0` and `e0`: the template reports
  `theta_0` in their place, labeled `a0 + e0`. Comparing it with the `.lst` needs the sum of the two
  estimates, and its SE needs their covariance, which the `.lst` prints only when the job used the `COV`
  option.
- **Quadrature:** adaptive Gauss-Hermite, each patient's nodes centered and scaled at the mode of its
  integrand. SAS's default chooses the number of points itself (the `QTOL=` rule) and prints it as
  "Quadrature Points" in the `.lst`. `N_NODES` set to a number fixes the count; `NULL` (the default) chooses
  it as SAS does: increase from 1 until -2 log L at the starting values changes by less than SAS's default
  tolerance. A ported job's parity run sets `N_NODES` to the `.lst`'s count. The report prints -2 log L at the
  count used and at twice it, at the final estimates. With no random effect (a selection step) the integral is
  skipped.
- **The SAS floor:** SAS sets `ll = -1e100` when a cell probability is at most 1e-8. The template applies no
  floor: it computes each cell's log probability directly, as `log plogis(a) + log plogis(-b) +
  log1p(-exp(b - a))` for the cell between cut points `b < a`, which stays exact in both tails, so a floor
  is never needed. It reports the number of cells at or below 1e-8 at the solution, taken at each patient's
  random-intercept mode rather than at every quadrature node, so the count does not grow with the number of
  points. Any such cell in a ported job is a parity warning, since SAS would have scored it as impossible.

`ordinal::clmm()` was rejected as the engine because it cannot estimate a shape (fact 2) and uses the
opposite sign. It is kept as a **test oracle** for the fixed-shape case if it accepts the offset: to be
checked when the tests are written, not assumed.

The fitting code lives in the template, as `mm`'s and `vt-fit`'s do. A package function waits for a second
caller (`np` or a late-phase variant).

## 5. Study choices (`EDIT:` fields)

| choice | meaning | default |
|---|---|---|
| `DATASET`, `ANALYSIS_SET`, `WHERE` | as every template | `EDIT:` |
| `ID` | the subject the random intercept is on | `EDIT:` |
| `OUTCOME` | the ordinal grade column, integer `0..K` | `EDIT:` |
| `TIME` | the visit time | `EDIT:` |
| `T_MAX` | visits after it are dropped (a SAS `WHERE <time> le <number>`) | `NULL` |
| `PREDICTORS` | columns in `x'e` | `EDIT:` |
| `EARLY` | `list(thalf_log = , nu = , m = , estimate = c())`; `estimate` names the shape parameters freed | `EDIT:` |
| `RANDOM` | `TRUE` for the final step, `FALSE` for a selection step | `TRUE` |
| `START` | named starting values on SAS's scale (`a0`, `a1`, ..., `e0`, `e1`, ..., `logsigu`) | `NULL`: data-driven |
| `N_NODES` | quadrature points; `NULL` chooses them as SAS does (§4) | `NULL` |
| `PREDICT_AT`, `PREDICT_TIMES` | the covariate settings and times for saved predictions | `EDIT:` |

`START` matters more here than in `mm`: the shape parameters make the likelihood multi-modal, and the SAS
`PARMS` values are the job's record of where it converged. `a0` and `e0` in `START` are summed into
`theta_0`.

## 6. Guards

The template stops, and says why, when:

- `OUTCOME` is not integer `0..K` with every level seen, or `K < 1`;
- a `PREDICTORS` column is not numeric, or a row is incomplete (NLMIXED drops it; the template reports how
  many and drops them, as SAS does);
- the shape is one §4 does not fit: Case 3 with `m != 1`, or a sign pair the macro leaves undefined;
- `EARLY$estimate` frees a parameter §4 keeps fixed: one whose start is 0, or `m` in Case 3;
- a time at or below zero remains after `WHERE`, or `log g1(t)` is not finite. Times at zero must be
  filtered by `WHERE`, as the SAS jobs do; the template does not drop them on its own;
- the fit did not converge, or the Hessian is not positive definite. SAS prints a warning and carries on;
  the template stops, since standard errors from a singular Hessian are not results.

## 7. Report and saved output

- Estimates table on SAS's scale (§4): `theta_0` labeled `a0 + e0`, `a1..a(K-1)`, `e1..`, `logsigu`, shape
  parameters when estimated; SE, z, p. A one-line note on the sign convention.
- -2 log L, AIC, the counts SAS prints (subjects, observations), the quadrature points used, and the shape
  `g1(t)` plotted over `TIME`.
- Empirical Bayes `u` per subject, the analogue of SAS's `RANDOM ... out=`.
- `nm.rds` for `np`: the estimates, their covariance, the shape, and population-average `P(Y >= k | t)` over
  `PREDICT_TIMES` at `PREDICT_AT`, integrated over `u` (not at `u = 0`, which is the conditional curve).
  The integration choice is printed with the figure.

**Not in the first cut:** a live late phase, a constant phase, random slopes, multiple imputation, a
covariate-dependent shape, and any `general(ll)` likelihood other than the cumulative logit of §3.

## 8. The converter

A new converter in the `migrate_job()` series, filling a choice only when the SAS states it exactly, as
`lm`, `rm` and `mm` do.

### 8.1 Reading which steps run: new work

`mm` cannot be followed here. `.sas_proc_walk()` treats a PROC inside a `%MACRO` definition as not live, and
`mm` refuses a job that calls any macro outside its allowlist (`R/migrate-mm.R`, the checks after
`.sas_proc_walk()`). Every job that motivated `nm` fits inside its step macros and calls `%decompos` and a
study `%vars` macro, so that path would migrate none of them.

The logic that decides which macro a live statement calls exists only in the `hm` converter
(`R/migrate-hm.R`, the macro-span and `called` iteration near its top). The `nm` converter needs it, so
**it moves into a shared helper** used by both, with `hm`'s tests run unchanged as the check that the move
changed nothing. On top of it, `nm`:

- treats a `PROC NLMIXED` as live when it is outside every macro, or inside macros that all run;
- allows two macro calls besides the job's own step macros: `%decompos(...)` and the `%vars` call after a
  `%inc` of the study's `vars.sas`, each with the `%inc` / `filename` lines that bring it in. Any other
  macro call or `%INCLUDE` migrates nothing, as in `mm`.

### 8.2 What it fills

| choice | from the SAS | when |
|---|---|---|
| `ID` | `RANDOM ... SUBJECT=` | as `mm` |
| `RANDOM` | a live `RANDOM` statement | `FALSE` when the step has none |
| `OUTCOME` | the `MODEL <y> ~ general(ll)` response | `y` itself, or one plain copy `y1 = y` in the DATA step that writes the fit's dataset |
| `START` | `PARMS name=value ...` | every value a number, read up to the statement's `;` (§8.4) |
| `EARLY` | the `%decompos(_complet=0, _time=, _thalf=, _nu=, _m=)` call | each argument a number, or a name set to a number (directly or via `exp()` of one) in a plain statement in the step, or a name in `PARMS` (then it goes in `estimate`) |
| `TIME` | `_time=` of that call | a column, not a derived variable |
| `PREDICTORS` | the columns in `mue = exp(e0 + e1*x1 + ...)` | each term `e<j>*<column>`, and only once `EARLY` is known |
| `N_NODES` | `QPOINTS=` on `PROC NLMIXED` | a number above 1; absent leaves `NULL` (SAS's adaptive choice) |
| `T_MAX`, `WHERE` | the DATA step's `WHERE` | `<TIME> le <number>` goes to `T_MAX`; `<OUTCOME> ^= .` is dropped (the template drops incomplete rows); everything else, `<TIME> gt 0` included, stays in `WHERE`, since the template stops on time zero rather than filtering it (§6) |

The likelihood is recognized, not translated: the converter checks that the step's `IF` ladder is the
cumulative logit of §3 for `K + 1` levels with `c_k = eta*exp(a0+...+ak)` for k = 0..K-1, and that `eta`
is `muo*(mue*g1)` with `muo = exp(u)`, or `mue*g1` with no random effect. Any other ladder, any other `eta`,
or a second live `%decompos` migrates nothing.

### 8.3 What stays as `EDIT:`, or gets a report row

- `DATASET` (the SAS reads a library dataset through the `%vars` macro, which derives columns), `ANALYSIS_SET`,
  `PREDICT_AT`, `PREDICT_TIMES`.
- A row deletion such as `if <event>=1 and <time> > <event time> then delete` gets a report row naming it,
  since `WHERE` cannot express it without a derived column.
- `RANDOM ... OUT=` gets a report row: the template saves the empirical Bayes `u` itself.
- `ESTIMATE`, `CONTRAST` and `PREDICT` statements each get a report row and are not translated: they are
  computed after the fit and the template has no equivalent choice. An `ID` statement is dropped with a
  report row; it names columns for SAS's output datasets only.
- `COV` and other output options (`CORR`, `ECOV`) are dropped with a report row; the template always saves
  the covariance.
- `TECH=` and other optimizer options change only the path to the same optimum; each gets a report row.
- `BOUNDS a1>0, ...` on the cut-point increments are dropped (the parameterization enforces them). Any other
  bound holds `START` and `EARLY` with a report row.

### 8.4 Hazards the requesting study's jobs show

- **Which step runs.** A job defines a selection and a final macro and may call either, both or neither; a
  commented call does not run (§8.1). When both run, the converter migrates the final step (the one with a
  live `RANDOM`) and gives the selection step's freed shape parameters and their `PARMS` values a report
  row, so the author can see where the fixed shape came from. Two final steps migrate nothing.
- **A `;` inside `PARMS`.** SAS ends the statement at the first `;`, so only the names before it are
  parameters: those are `START`, and only those count as "in `PARMS`" for `EARLY`. What follows is read
  as SAS reads it: a statement holding several `name = number` pairs with no `;` between them is not a valid
  SAS statement, so the step stops with a syntax error, and **nothing migrates** from a step containing one,
  with a report row saying why.
- **Commented phases and random statements.** Comments are stripped before anything is read, as every
  converter does; a commented `RANDOM` means no random effect.

### 8.5 Nothing migrates when

- there is no live `PROC NLMIXED`, or a macro call or `%INCLUDE` outside §8.1's allowance may bring one in;
- the `MODEL` is not `general(...)`, or the likelihood is not recognized (§8.2);
- the `%decompos` shape is one §4 does not fit (Case 3 with `_m` other than 1, or a sign pair the macro
  leaves undefined), read from the fixed values or from the `PARMS` starts when estimated;
- `PARMS` frees a shape parameter §4 keeps fixed: one whose start is 0, or `_m` in a Case 3 shape
  (`_nu` < 0), even when its start is 1;
- `%decompos` is called live with `_complet=` other than 0, or its arguments are expressions in data columns
  (a covariate-dependent shape);
- the step has a `BY` or `REPLICATE` statement, or more than one `RANDOM` effect;
- `PROC NLMIXED` sets an option that changes the estimates and that the template does not offer: `NOAD`
  (non-adaptive quadrature), `METHOD=FIRO` or `METHOD=HARDY`, or `QPOINTS=1` (the Laplace approximation),
  since each would migrate silently to different estimates.

## 9. Catalog and documentation

When the template lands, the `nm` row's `spec` points to this file and its `status` stays `in-flight`, with
`r_exemplars` unchanged, until the `migrate_job()` NLMIXED converter (§8) lands. The row then moves to
`built` and `r_exemplars` counts the template (John, 2026-12-19). A method article (`vignettes/articles/`) follows the `mm` one: the model, the reduction to an
offset, the aliasing, the sign, and how to read a ported job against its `.lst`. `NEWS.md` entry and a patch
bump with the implementation PR only, not with this spec, landing in 1.7.9 or a later 1.7.x patch.

## 10. Open inputs

### 10.1 Census (John runs it on lri)

The catalog's 121 `nm` jobs are counted by prefix. Before the converter's scope is fixed, count the
`PROC NLMIXED` shapes among them:

```bash
OUT=/studies/general/_development/nm-census-20261218; mkdir -p "$OUT"
find /studies -type f -iname 'nm.*.sas' -not -path '*/_development/*' -print0 2>/dev/null \
| xargs -0 perl -0777 -ne '
    s{/\*.*?\*/}{}gs; s{^\s*\*[^;]*;}{}gm; $_ = lc;
    my %c; $c{$1}++ while /%decompos\s*\((?:[^()]|\([^()]*\))*?_complet\s*=\s*(\d)/g;
    printf "%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\n", $ARGV,
      /proc\s+nlmixed/ ? 1 : 0, /general\s*\(/ ? 1 : 0, /%decompos\s*\(/ ? 1 : 0,
      /^\s*random\s+\w+\s*~/m ? 1 : 0, /parms[^;]*\b(?:thalf\w*|nu\d*)\s*=/ ? 1 : 0,
      /proc\s+nlin\b/ ? 1 : 0, join(",", map {"$_:$c{$_}"} sort keys %c);
  ' > "$OUT/nm-shapes.tsv"
awk -F'\t' '{ n++; s=$1; sub(/\/[^\/]*$/, "", s);
  sub(/\/([0-9][0-9]_)?(analyses|graphs|datasets|distributions|descriptive|documents|estimates)$/, "", s); st[s]=1;
  nl+=$2; gen+=$3; dec+=$4; rnd+=$5; est+=$6; nlin+=$7 }
  END { printf "files %d studies %d | nlmixed %d general %d decompos %d random %d shape-in-parms %d nlin %d\n",
        n, length(st), nl, gen, dec, rnd, est, nlin }' "$OUT/nm-shapes.tsv"
```

Columns: path, `PROC NLMIXED`, `general(`, `%decompos`, live `RANDOM`, shape in `PARMS`, `PROC NLIN`, and
the live `_complet=` values with counts. The `%decompos` pattern allows one level of parentheses in an
argument, such as `_thalf=exp(x)`. A study is the file's folder, less a trailing taxonomy folder when there is
one, so a job kept outside the taxonomy folders counts its own folder as a study; read the TSV for those. The
TSV holds paths and stays in `_development`; the summary line goes in this spec. The census answers: how many
are this family, how many have a live late (`_complet=1`) or other phase, and what the rest of the prefix is.

### 10.2 `%decompos` from its source

Answered 2026-12-19 from the library copy of `decomposition.sas` (the corpus kept outside this repo), which
agrees with the fit in §2.2. The macro computes `capgt` (G) and `gt` (g) for the phase, then:

| `_complet` | `_hazard` | `_cumhaz` | `_surviv` | `_density` |
|---|---|---|---|---|
| 0, incomplete | `gt`, the density g | `capgt` | `exp(-capgt)` | `gt*capgt` |
| 1, complete | `_density/_surviv` | `-log(_surviv)` | `1-capgt`, clamped to [1E-15, 0.9999999] | `gt` |

So `_complet=0` puts g into the likelihood, as the template does.

**The two library copies differ, and the job's own copy decides.** `decomposition_JR.sas` has no survival
clamps in its `_complet=1` branch: it sets `_surviv=1-capgt`, then `-log(_surviv)` and `gt/_surviv`, which
divides by zero when G rounds to 1. It also adds `%ln` and `%ex` helpers. The `_complet=0` branch, the only
one the template fits, is the same in both. A late phase, if the census shows live ones, takes its clamp
policy from whichever copy the job `%INCLUDE`s, read from the job; parity for that phase is defined
against that copy only. Neither copy was compared with `!MACROS` on lri byte for byte.

**Case 3 differs from TemporalHazard.** For `m > 0`, `nu < 0` the macro sets
`rho = -nu*thalf*((2**m-1)**nu)`; `hzr_decompos()` puts `(2^m-1)/m` inside the power, for parity with the C
HAZARD program. They agree at `m = 1` and nowhere else: at `m = 2`, `nu = -1`, `thalf = 1`, the macro gives
G(1) = 1 - 1/sqrt(7) = 0.622 and `hzr_decompos()` gives 0.5, and g differs with it. Under the macro's
scaling `thalf` is not the half-time when `m != 1`. Every other case the macro defines agrees to 1e-8
(checked on a grid of `m` in {2, 1, 0.5, 0, -0.5, -2} by `nu` in {2, 1, 0.5, 0, -0.5, -1, -2}). §4 and §8.5
therefore refuse Case 3 with `m != 1` in the first cut. Supporting it later means evaluating the macro's
own Case 3 formulas in the engine, with a synthetic oracle built from them (§11.7).

## 11. Verification

1. **Parity on the requesting study,** run on lri by John: the template, from the converter's output for the
   reference final step, with `N_NODES` set to the `.lst`'s quadrature points. Estimates within 1% of SAS's
   (relative; absolute 0.01 for an estimate under 1 in size). Before a -2 log L tolerance is set, explain
   the reference refit's gap of 0.44: refit at SAS's point count with adaptive quadrature, then with SAS's
   floor, and record which closes it. Parity results stay on lri with the study.
2. **Simulation:** data generated from §3 with known parameters and a fixed shape; estimates recovered
   within 2 SE over 200 replicates, run in `tests/` at a small size and in full offline.
3. **Estimated shape:** a selection step (no random effect, `thalf1l` and `nu1` free) reproduces its `.lst`
   estimates within the tolerance of 11.1, run on lri.
4. **Converter:** unit tests on **synthetic** SAS fixtures written for each hazard in §8.4, each report
   row in §8.3 and each rule in §8.5. Fixtures carry generic column names and invented numbers, nothing taken
   from a study's job.
5. **Quadrature:** adaptive with `N_NODES = NULL` against fixed 121 points on simulated data with a
   random-intercept SD near 2.
6. **Shared macro helper:** `hm`'s converter tests pass unchanged after the move (§8.1).
7. **Shape oracle:** for each sign case §4 fits, `hzr_decompos()`'s G and g match the macro's formulas,
   transcribed into the test, to 1e-8 on a grid of times; and a Case 3 shape with `m != 1` stops the
   template and migrates nothing. Synthetic engine and converter cases with the parameter free: `m`
   free in Case 3 starting at 1, `nu` free starting at 0, and `m` free starting at 0 are each refused; `nu`
   free in Case 3 with `m` fixed at 1 fits, and its `nu` stays negative. The macro formulas are the test's oracle, not the engine's code.

## 12. Build order

1. Answer §10.1 (§10.2 answered 2026-12-19).
2. Template with fixed shape and `RANDOM = TRUE`; parity (§11.1).
3. Estimated shape and `RANDOM = FALSE`; §11.3.
4. Shared macro helper (§8.1), then the converter; §11.4 and §11.6.
5. Catalog, article, NEWS, patch bump in 1.7.9 or a later 1.7.x.
