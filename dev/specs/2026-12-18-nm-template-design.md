# Non-linear model template: `nm`, and its `migrate_job()` converter

**Date:** 2026-12-18
**Status:** Draft for John Ehrlinger's review. Two inputs are open (§10): the corpus census and a
one-line confirmation of `%decompos` from its source. No implementation until the spec is approved.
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

### 2.1 The study that asked

ST1327 (radiation-associated mitral valve disease, postoperative TR grade over time) has 7 `nm.*` jobs in
`/studies/cardiac/valves/mitral/radiation/analyses/`. All seven are one program with different covariates or
cohorts: `nm.tvregn.u`, `.uxx`, `.mult`, `.mild`, `.mod`, `.matchedtr12`, and the R comparator below.

Each program has two steps, each in its own macro:

| step | macro | random effect | phase shape | purpose |
|---|---|---|---|---|
| selection | `%select` | none (the `RANDOM` statement is commented out) | estimated in 3 jobs (`thalf1l`, `nu1` in `PARMS`), fixed in 3 | find the shape and the covariates |
| final | `%final` | `random u ~ normal(0, exp(2*logsigu)) subject=ccfid` | fixed at the selection step's values | the reported model |

`.mild.lst` shows the selection step estimating the shape: `thalf1l` 2.12 (SE 0.58), `nu1` -1.14 (SE
0.058). The final steps then fix `thalf1l = 1.699`, `nu1 = -1.267`, `m1 = 0` as programming statements.

In `nm.tvregn.u.sas` the call to the final step is commented out (`*%final;`), so only the selection step
ran. In the same file's final step a `;` falls inside the `PARMS` list (`nu1=-1.267; thalf1l=1.699`). Both
are converter hazards (§8.3).

A late phase (`_complet=1`) appears in 4 of the 6 SAS jobs, always commented out, with its half-life a
linear predictor in its own covariates: `thalf2 = exp(l0 + l1*in_gfr + ...)`. No job here has a constant
phase or a live late phase.

### 2.2 The reference implementation

`nm.tvregn.u.mult.rcompare.qmd` (same folder, written 2026-12-18) refits the final step of
`nm.tvregn.u.mult.sas` by direct likelihood. It was rendered on lri on 2026-12-18 against the
2026-12-17 data build:

- **Data:** 1,274 echoes on 371 patients, the same as the SAS `.lst`.
- **Shape:** with `g1` taken as each of `TemporalHazard::hzr_decompos()`'s three outputs:

  | `g1` | -2 log L | SAS -2 log L |
  |---|---|---|
  | `h`, hazard | 2544.63 | 2534.5 |
  | **`g`, density** | **2534.06** | 2534.5 |
  | `G`, CDF | 3430.82 | 2534.5 |

- **Estimates** with `g`: every one within 0.017 of SAS, and every SE within 0.007.

  | parameter | SAS | R | difference |
  |---|---|---|---|
  | theta0 = a0 + e0 | -0.7139 | -0.7107 | 0.0032 |
  | a1 | 3.1769 | 3.1818 | 0.0049 |
  | a2 | 3.5636 | 3.5674 | 0.0038 |
  | e1 sp_tv | 3.3316 | 3.3478 | 0.0162 |
  | e2 tvrg_com | -1.0263 | -1.0287 | -0.0024 |
  | e3 age_e | 0.3867 | 0.3853 | -0.0014 |
  | e4 female | -0.7742 | -0.7740 | 0.0002 |
  | logsigu | 0.8027 | 0.8088 | 0.0061 |

- **Quadrature:** 61 fixed Gauss-Hermite points gave -2 log L 2534.064; 121 points gave 2534.141 at the
  same estimates. The comparator's own target was a change well under 0.01, so 0.077 misses it. The
  random-intercept SD is about 2.2 (exp(0.80)), wide enough that fixed points centered at zero
  under-sample each patient's mode. §4 takes adaptive quadrature from this.

So, by fit, **`_hazard` with `_complet=0` is the density `g`**: the hazard is 10 log-likelihood units worse
and the CDF is 900 worse. §10.2 asks for the one-line confirmation from the macro's source.

## 3. The model family

TR grade `Y` in `0..K` at each visit, cumulative logit, patient random intercept `u`:

```
P(Y <= k) = c_k / (1 + c_k)
c_k       = eta * exp(a0 + a1 + ... + ak)            a1..aK > 0  (BOUNDS)
eta       = exp(u) * exp(e0 + x'e) * g1(t)          u ~ N(0, exp(logsigu)^2)
g1(t)     = %decompos(_complet=0, _time=t, _thalf=exp(thalf1l), _nu=nu1, _m=m1)
```

On the logit scale:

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

**Sign:** a positive `e_j` raises `P(Y <= k)`, so **a positive coefficient means less TR**. That is the
opposite of `ordinal::clm`'s and `MASS::polr`'s convention, and the report says so above the estimates.

A late phase multiplies `eta` by `g2(t)` with `thalf2 = exp(l0 + z'l)`, so its covariates change the shape,
not the level. That is outside the first cut (§7) until the census shows a live one.

## 4. Engine

The template's own likelihood, as the comparator's, minimized with `stats::nlminb()`, with the Hessian from
`stats::optimHess()`. No new dependency. TemporalHazard (already in Suggests) gives `hzr_decompos()`.

- **Parameters on the fitting scale:** `theta_0`, then `log a_k` for k >= 1 (so `a_k > 0` needs no bounds),
  `e`, `logsigu`, and, when estimated, `thalf1l`, `nu1`, `m1`. Reported back on SAS's scale with
  delta-method SEs, so a ported job's table reads row for row against its `.lst`.
- **Quadrature:** adaptive Gauss-Hermite: each patient's nodes are centered and scaled at the mode of its
  integrand, as SAS's default. `N_NODES` defaults to 15. The report prints -2 log L at `N_NODES` and at
  twice `N_NODES` at the final estimates, and stops if they differ by more than 0.01 (§6). With no random
  effect (a selection step) the integral is skipped.
- **The SAS floor:** SAS sets `ll = -1e100` when a cell probability is at most 1e-8. The template floors at
  1e-300 for numerical safety and reports the number of cells under 1e-8 at the solution; any such cell
  in a ported job is a parity warning, since SAS would have scored it as impossible.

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
| `T_MAX` | visits after it are dropped (the SAS `WHERE iv_echo le 12`) | `NULL` |
| `PREDICTORS` | columns in `x'e` | `EDIT:` |
| `EARLY` | `list(thalf_log = , nu = , m = , estimate = c())`; `estimate` names the shape parameters freed | `EDIT:` |
| `RANDOM` | `TRUE` for the final step, `FALSE` for a selection step | `TRUE` |
| `START` | named starting values on SAS's scale (`a0`, `a1`, ..., `e0`, `e1`, ..., `logsigu`) | `NULL`: data-driven |
| `N_NODES` | quadrature points | 15 |
| `PREDICT_AT`, `PREDICT_TIMES` | the covariate settings and times for saved predictions | `EDIT:` |

`START` matters more here than in `mm`: the shape parameters make the likelihood multi-modal, and the SAS
`PARMS` values are the job's record of where it converged. `a0` and `e0` in `START` are summed into
`theta_0`.

## 6. Guards

The template stops, and says why, when:

- `OUTCOME` is not integer `0..K` with every level seen, or `K < 1`;
- a `PREDICTORS` column is not numeric, or a row is incomplete (NLMIXED drops it; the template reports how
  many and drops them, as SAS does);
- a time is at or below zero, or `log g1(t)` is not finite;
- the fit did not converge, or the Hessian is not positive definite. SAS printed a warning and carried on
  (`nm.tvregn.u.log`); the template stops, since standard errors from a singular Hessian are not results;
- the quadrature check in §4 fails.

## 7. Report and saved output

- Estimates table on SAS's scale: `theta_0` (labeled `a0 + e0`), `a1..aK`, `e1..`, `logsigu`, shape
  parameters when estimated; SE, z, p. A one-line note on the sign convention.
- -2 log L, AIC, the counts SAS prints (subjects, observations), the shape `g1(t)` plotted over `TIME`.
- Empirical Bayes `u` per subject, the analogue of SAS's `out=rand_out`.
- `nm.rds` for `np`: the estimates, their covariance, the shape, and population-average `P(Y >= k | t)` over
  `PREDICT_TIMES` at `PREDICT_AT`, integrated over `u` (not at `u = 0`, which is the conditional curve).
  The integration choice is printed with the figure.

**Not in the first cut:** a live late phase, a constant phase, random slopes, multiple imputation, a
covariate-dependent shape, and any `general(ll)` likelihood other than the cumulative logit of §3.

## 8. The converter

Fourteenth in the converter series, after `mm`. It reads `PROC NLMIXED` through `.sas_proc_walk()`, and
fills a choice only when the SAS states it exactly, as `lm`, `rm` and `mm` do.

### 8.1 What it fills

| choice | from the SAS | when |
|---|---|---|
| `ID` | `RANDOM ... SUBJECT=` | as `mm` |
| `RANDOM` | a live `RANDOM` statement | `FALSE` when the step has none |
| `OUTCOME` | the `MODEL <y> ~ general(ll)` response | `y` itself, or one plain copy `y1 = y` in the DATA step that writes the fit's dataset |
| `START` | `PARMS name=value ...` | every value a number; a `;` inside the list ends it (§8.3) |
| `EARLY` | the `%decompos(_complet=0, _time=, _thalf=, _nu=, _m=)` call | each argument a number, or a name set to a number (directly or via `exp()` of one) in a plain statement in the step, or a `PARMS` name (then in `estimate`) |
| `TIME` | `_time=` of that call | a column, not a derived variable |
| `PREDICTORS` | the columns in `mue = exp(e0 + e1*x1 + ...)` | each term `e<j>*<column>`, and only once `EARLY` is known |
| `T_MAX`, `WHERE` | the DATA step's `WHERE` | `<TIME> le <number>` goes to `T_MAX`; `<TIME> gt 0` and `<OUTCOME> ^= .` are dropped as the template's own guards; anything else keeps `WHERE` |

The likelihood is recognized, not translated: the converter checks that the step's `IF` ladder is the
cumulative logit of §3 for `K + 1` levels with `c_k = eta*exp(a0+...+ak)`, and that `eta` is
`muo*(mue*g1)` with `muo = exp(u)`, or `mue*g1` with no random effect. Any other ladder, any other `eta`,
or a second live `%decompos` migrates nothing.

### 8.2 What stays as `EDIT:`

`DATASET` (the SAS reads a library dataset through a `%vars` include that derives columns such as
`age_e`), `ANALYSIS_SET`, a row deletion such as `if ev_reop=1 and iv_echo>iv_reop then delete` (it gets a
report row naming it, since the template's `WHERE` cannot express "after the patient's reoperation"
without the column), `PREDICT_AT`, `PREDICT_TIMES` and `N_NODES`.

### 8.3 Hazards the ST1327 jobs show

- **Which step runs.** A job defines `%select` and `%final` and may call either, both or neither; a commented
  call (`*%final;`) does not run. The converter reads the steps whose macro is called by a live statement.
  When both run, it migrates the final step (the one with a live `RANDOM`) and gives the selection step's
  freed shape parameters and their `PARMS` values a report row, so the author can see where the fixed
  shape came from. Two final steps migrate nothing.
- **A `;` inside `PARMS`.** SAS ends the statement there and reads the rest as programming statements.
  The converter reads the `PARMS` values up to the first `;`, and gives every name after it a report row,
  since whether SAS treated it as a parameter cannot be read from the source. Whether that job ran at all
  is in its `.log`, which the converter does not read.
- **Commented phases and random statements.** Comments are stripped before anything is read, as every
  converter does; a commented `RANDOM` means no random effect.
- **`BOUNDS`.** `a1>0, a2>0, ...` are expected and dropped (the template's parameterization enforces them).
  Any other bound holds `START` and `EARLY` with a report row.

### 8.4 Nothing migrates when

- there is no live `PROC NLMIXED`, or a macro call or `%INCLUDE` other than the `%decompos` include and
  the study's `vars` include may bring one in;
- the `MODEL` is not `general(...)`, or the likelihood is not recognized (§8.1);
- `%decompos` is called with `_complet=` other than 0 live, or its arguments are expressions in data columns
  (a covariate-dependent shape);
- the step has a `BY`, `REPLICATE` or `PREDICT` statement, or more than one `RANDOM` effect.

## 9. Catalog and documentation

When the template lands: `nm` row `status` to `built`, `spec` to this file, and `r_exemplars` counts the
template. A method article (`vignettes/articles/`) follows the `mm` one: the model, the reduction to an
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
    my %c; $c{$1}++ while /%decompos\s*\([^)]*_complet\s*=\s*(\d)/g;
    printf "%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\n", $ARGV,
      /proc\s+nlmixed/ ? 1 : 0, /general\s*\(/ ? 1 : 0, /%decompos\s*\(/ ? 1 : 0,
      /^\s*random\s+\w+\s*~/m ? 1 : 0, /parms[^;]*\b(?:thalf\w*|nu\d*)\s*=/ ? 1 : 0,
      /proc\s+nlin\b/ ? 1 : 0, join(",", map {"$_:$c{$_}"} sort keys %c);
  ' > "$OUT/nm-shapes.tsv"
awk -F'\t' '{ n++; s=$1; sub(/\/(analyses|graphs|datasets)\/.*/, "", s); st[s]=1;
  nl+=$2; gen+=$3; dec+=$4; rnd+=$5; est+=$6; nlin+=$7 }
  END { printf "files %d studies %d | nlmixed %d general %d decompos %d random %d shape-in-parms %d nlin %d\n",
        n, length(st), nl, gen, dec, rnd, est, nlin }' "$OUT/nm-shapes.tsv"
```

Columns: path, `PROC NLMIXED`, `general(`, `%decompos`, live `RANDOM`, shape in `PARMS`, `PROC NLIN`, and
the live `_complet=` values with counts. The TSV holds paths and stays in `_development`; the summary line
goes in this spec. The census answers: how many are this family, how many have a live late (`_complet=1`)
or other phase, and what the rest of the prefix is.

### 10.2 `%decompos` from its source

The fit settles `_complet=0` as the density `g` (§2.2). Confirm it from `!MACROS/decomposition.sas` on
lri: the line that sets `_hazard` when `_complet=0`. The same read answers what `_complet=1` (and any other
value) returns, which the late phase will need.

## 11. Verification

1. **Parity on ST1327:** the template, with the converter's output for `nm.tvregn.u.mult.sas`, reproduces
   the comparator's table in §2.2 within 0.01 per estimate and -2 log L within 0.5 of SAS's 2534.5. Run on
   lri by John.
2. **Simulation:** data generated from §3 with known parameters and a fixed shape; estimates recovered
   within 2 SE over 200 replicates, run in `tests/` at a small size and in full offline.
3. **Estimated shape:** the selection step of `nm.tvregn.u.mild.sas` (no random effect, `thalf1l` and `nu1`
   free) reproduces its `.lst` estimates (2.12 and -1.14).
4. **Converter:** unit tests on fixtures written from the ST1327 shapes (without data), one per hazard in
   §8.3 and per "nothing migrates" rule in §8.4.
5. **Quadrature:** adaptive 15 points against fixed 121 at the ST1327 estimates.

## 12. Build order

1. Answer §10.1 and §10.2.
2. Template with fixed shape and `RANDOM = TRUE`; parity (§11.1).
3. Estimated shape and `RANDOM = FALSE`; §11.3.
4. Converter; §11.4.
5. Catalog, article, NEWS, patch bump.
