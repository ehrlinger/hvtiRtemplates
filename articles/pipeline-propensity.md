# The propensity pipeline: score, match, balance, outcome

A propensity analysis is five jobs, not one. One job fits the score. One
matches on it. Two show whether the match worked, and the last fits the
outcome on the matched patients. Each job reads what an earlier one
saved, so no job refits the model, and every job downstream of the match
reads the same match.

This article is the order to run them in and the settings that join one
to the next. Each template’s own text explains its choices. What no
single template can tell you is what the *next* job needs from it, and
that is where a chain breaks: a job that renders cleanly but reads the
wrong dataset, or draws no matched figure because nobody told it there
was a match.

## The chain

![](data:image/svg+xml;base64,PHN2ZyB2aWV3Ym94PSIwIDAgNjYwIDI1MCIgcm9sZT0iaW1nIiBhcmlhLWxhYmVsbGVkYnk9InBzLWNoYWluLXRpdGxlIiBzdHlsZT0id2lkdGg6IDEwMCU7IGhlaWdodDogYXV0bzsgY29sb3I6IGluaGVyaXQ7IiB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIGZvbnQtZmFtaWx5PSJzeXN0ZW0tdWksIHNhbnMtc2VyaWYiIGZvbnQtc2l6ZT0iMTMiPjx0aXRsZSBpZD0icHMtY2hhaW4tdGl0bGUiPlRoZSBwcm9wZW5zaXR5IGNoYWluOiBsbS1wcm9wZW5zaXR5X2JpbmFyeSBzYXZlcyBhIHNjb3JlLCBjbS1tYXRjaCByZWdpc3RlcnMKICAgIG1hdGNoX3NldCwgYW5kIGRjLXN0ZGRpZmYsIGxwLW1pcnJvciBhbmQgY20tY294IHJlYWQgaXQ8L3RpdGxlPgo8ZGVmcz48bWFya2VyIGlkPSJwcy1hcnJvdyIgdmlld2JveD0iMCAwIDEwIDEwIiByZWZ4PSI5IiByZWZ5PSI1IiBtYXJrZXJ3aWR0aD0iNyIgbWFya2VyaGVpZ2h0PSI3IiBvcmllbnQ9ImF1dG8iPjxwYXRoIGQ9Ik0wLDAgTDEwLDUgTDAsMTAgeiIgZmlsbD0iY3VycmVudENvbG9yIiAvPjwvbWFya2VyPjwvZGVmcz48ZyBmaWxsPSJub25lIiBzdHJva2U9ImN1cnJlbnRDb2xvciIgc3Ryb2tlLXdpZHRoPSIxLjUiPjxyZWN0IHg9IjEwIiB5PSIyMCIgd2lkdGg9IjE3MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iMjQ1IiB5PSIyMCIgd2lkdGg9IjE3MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iNDgwIiB5PSIyMCIgd2lkdGg9IjE3MCIgaGVpZ2h0PSI0NiIgcng9IjYiIC8+PHJlY3QgeD0iMjQ1IiB5PSIxNzAiIHdpZHRoPSIxNzAiIGhlaWdodD0iNDYiIHJ4PSI2IiAvPjxyZWN0IHg9IjQ4MCIgeT0iMTcwIiB3aWR0aD0iMTcwIiBoZWlnaHQ9IjQ2IiByeD0iNiIgLz48L2c+PGcgZmlsbD0ibm9uZSIgc3Ryb2tlPSJjdXJyZW50Q29sb3IiIHN0cm9rZS13aWR0aD0iMS4yIiBtYXJrZXItZW5kPSJ1cmwoI3BzLWFycm93KSI+PGxpbmUgeDE9IjE4MCIgeTE9IjQzIiB4Mj0iMjQzIiB5Mj0iNDMiPjwvbGluZT48bGluZSB4MT0iNDE1IiB5MT0iNDMiIHgyPSI0NzgiIHkyPSI0MyI+PC9saW5lPjxsaW5lIHgxPSIzMzAiIHkxPSI2NiIgeDI9IjMzMCIgeTI9IjE2OCI+PC9saW5lPjxsaW5lIHgxPSI0MDAiIHkxPSI2NiIgeDI9IjUwMCIgeTI9IjE2OCI+PC9saW5lPjxwYXRoIGQ9Ik05NSw2NiBMOTUsMjQwIEw1NjUsMjQwIEw1NjUsMjE4IiAvPjwvZz48ZyBmaWxsPSJjdXJyZW50Q29sb3IiIHRleHQtYW5jaG9yPSJtaWRkbGUiPjx0ZXh0IHg9Ijk1IiB5PSI0MCIgZm9udC13ZWlnaHQ9IjYwMCI+bG0tcHJvcGVuc2l0eV9iaW5hcnk8L3RleHQ+PHRleHQgeD0iOTUiIHk9IjU3Ij5maXRzIHRoZSBzY29yZTwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjQwIiBmb250LXdlaWdodD0iNjAwIj5jbS1tYXRjaDwvdGV4dD48dGV4dCB4PSIzMzAiIHk9IjU3Ij5tYXRjaCBhbmQgd2VpZ2h0czwvdGV4dD48dGV4dCB4PSI1NjUiIHk9IjQwIiBmb250LXdlaWdodD0iNjAwIj5jbS1jb3g8L3RleHQ+PHRleHQgeD0iNTY1IiB5PSI1NyI+dGhlIG91dGNvbWU8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSIxOTAiIGZvbnQtd2VpZ2h0PSI2MDAiPmRjLXN0ZGRpZmY8L3RleHQ+PHRleHQgeD0iMzMwIiB5PSIyMDciPmJhbGFuY2UgdGFibGU8L3RleHQ+PHRleHQgeD0iNTY1IiB5PSIxOTAiIGZvbnQtd2VpZ2h0PSI2MDAiPmxwLW1pcnJvcjwvdGV4dD48dGV4dCB4PSI1NjUiIHk9IjIwNyI+bWlycm9yZWQgaGlzdG9ncmFtPC90ZXh0Pjx0ZXh0IHg9IjIxMiIgeT0iMzUiIGZvbnQtc2l6ZT0iMTEiPnNjb3JlPC90ZXh0Pjx0ZXh0IHg9IjQ0NyIgeT0iMzUiIGZvbnQtc2l6ZT0iMTEiPm1hdGNoX3NldDwvdGV4dD48dGV4dCB4PSIzMDAiIHk9IjEyMCIgZm9udC1zaXplPSIxMSI+bWF0Y2hfc2V0PC90ZXh0Pjx0ZXh0IHg9IjQ3OCIgeT0iMTIwIiBmb250LXNpemU9IjExIj5tYXRjaCBmbGFnPC90ZXh0Pjx0ZXh0IHg9IjMzMCIgeT0iMjM2IiBmb250LXNpemU9IjExIj5zY29yZSAodGhlIG1pcnJvciByZWFkcyB0aGUgYnVuZGxlIGl0c2VsZik8L3RleHQ+PC9nPjwvc3ZnPg==)

Each arrow is a file one job saves and another reads. `cm-cox` also
reads the score, to check that the match it is handed was made on it.

| job | reads | writes |
|----|----|----|
| `lm-propensity_binary` | the built dataset | `estimates/lm-propensity_binary.rds`, the score bundle |
| `cm-match` | the score bundle, and the data the propensity job read, read again and checked against it | the dataset `match_set`: the cohort plus `ps`, `ps_logit`, `match`, `pair_id` and `weight`, and `match_wt` when `RATIO` is above 1 |
| `dc-stddiff` | `match_set` | the balance table and its figures |
| `lp-mirror` | the score bundle, and `match_set` for the match flag | the mirrored histograms |
| `cm-cox` | `match_set`, and the score bundle to check it | the hazard ratios, crude, matched and weighted |

⚠️ `cm-match` and `cm-cox` are **in flight**: they ship, and their tests
pass, but no study has yet run them for a paper. Read their first real
output against your own expectations.

## Scaffold the jobs

The jobs that read the score find it by their set, `<subject>-<type>`.
Give `cm-match` and `lp-mirror` the same subject and type as the
propensity job and they find the bundle with nothing to type. `cm-cox`
is the exception: its subject names the outcome, so it lives in a set of
its own and is told where the score is.

``` r

library(hvtiRtemplates)
add_job("lm", "treatment", "propensity", qualifier = "propensity_binary")
add_job("cm", "treatment", "propensity", qualifier = "match")
add_job("dc", "treatment", "propensity", qualifier = "stddiff")
add_job("lp", "treatment", "propensity", qualifier = "mirror")
add_job("cm", "death", "matched", qualifier = "cox")
```

`treatment` and `propensity` are examples. Use the study’s own names,
such as `tavr` and `propensity`, but use the same pair for the first
four jobs.

## Run them in order

### 1. Fit the score: `lm-propensity_binary`

Set `TREATMENT`, `TREATED_LEVEL` and the pre-treatment `PREDICTORS`, and
render. The report’s table of standardized differences is the balance
**before** any adjustment. It cannot show the balance after matching,
because this job does not match. That table comes from `dc-stddiff` at
step 3.

⚠️ **Fit the score on one row per patient if you are going to match.**
The job accepts stacked imputations (`IMPUTATION`) and pools the
coefficients with Rubin’s rules, but `cm-match` stops on them: a patient
on several rows could be paired with themselves, or twice.

### 2. Match and weight: `cm-match`

`cm-match` reads the saved score and makes a greedy match without
replacement: one control per treated patient by default, or up to
`RATIO` of them. The caliper defaults to 0.2 standard deviations of the
logit of the score (`CALIPER_SD`); set `CALIPER` instead, with
`CALIPER_SD <- NULL`, to reproduce an older job’s absolute caliper on
the probability scale. `SEED` fixes the order treated patients are taken
in, so the matched sets are the same at every render. `ESTIMAND` chooses
the question the weights answer, `"ATT"` by default, to match what the
match itself estimates.

**More than one control per treated patient.** Set `RATIO` above 1, as
the SAS greedy macros’ ratio does, and the controls are taken in rounds:
every treated patient, in the seeded order, takes its nearest control
inside the caliper before any takes a second. A treated patient that
finds fewer than `RATIO` keeps the ones it found, and the report counts
them. More controls use more of the control group and narrow the
interval, at the price that a set’s later controls sit further from
their treated patient.

A 1:k match is not a pair match, so `match_set` then carries `match_wt`:
1 for a treated patient, and 1/m for each of the m controls in its set,
so each set’s controls count as one patient. Every matched comparison of
a 1:k match must be weighted by it, and the jobs below say how. `RATIO`
above 1 needs hvtiRpropensity 0.2.7 or later.

**It takes two renders, on purpose.** Render first with
`REGISTER <- FALSE`. That writes the matched set and registers nothing.
Read the report: how many treated patients found no control, and what
the caliper cost. Then set `REGISTER <- TRUE` and render again. The set
is registered as `match_set` only if the draft report beside the job
names the same file, so the match every later job reads is the match
someone checked.

Until it is registered, a later job can read the file as a draft with
`DATASET <- "match_set.rds"`. A final render refuses an unregistered
file.

### 3. Check the balance: `dc-stddiff`

`dc-stddiff` does not read the score bundle, so it needs to be told
about the match. Its defaults read the built dataset and report the
unadjusted differences alone. Once `match_set` is registered, set:

``` r

DATASET      <- "match_set"
MATCH        <- "match"     # adds the matched comparison
MATCH_WEIGHT <- NULL        # "match_wt" when cm-match's RATIO is above 1
WEIGHT       <- "weight"    # adds the weighted comparison
GROUP        <- "tavr"      # the treatment column, as the propensity job named it
```

For a 1:k match, set `MATCH_WEIGHT <- "match_wt"`. The job stops on a
set that carries `match_wt` without it, because an unweighted matched
comparison would count each control as a whole patient.

If the treatment column is not coded 0/1, also set `GROUP_1` to its
treated value. List the propensity model’s predictors under `GAUSSIAN`,
`NONG_ORD`, `BINARY` and `CATEGORICAL`. The type chooses the formula, so
it is given, not guessed.

### 4. Draw the mirror: `lp-mirror`

`lp-mirror` reads the score bundle itself, so with its defaults it draws
all patients and the patients under the matching weights. The matched
figure needs the match flag:

``` r

DATASET      <- "match_set"
MATCH        <- "match"
MATCH_WEIGHT <- NULL        # "match_wt" when cm-match's RATIO is above 1
```

With `MATCH <- NULL`, the default, the matched figure is not drawn. For
a 1:k match, set `MATCH_WEIGHT <- "match_wt"`. The matched figure then
sums it, so each treated patient’s controls count as one patient, as
they do in `dc-stddiff` and `cm-cox`. The job stops on a set that
carries `match_wt` without it, because unweighted a 1:3 match would draw
three controls under every treated patient.

The weighted figure uses the matching weights saved in the score bundle,
not `cm-match`’s `weight` column. The two can differ, because
`cm-match`’s weights answer the `ESTIMAND` it was given.

### 5. Fit the outcome: `cm-cox`

`cm-cox` reads `match_set` by default and fits three models side by
side: crude on every scored patient, matched on the matched sets (the
primary result) and weighted on every weighted patient. Its variance
accounts for the matching through `pair_id`, which names each patient’s
set. For a 1:k match it weights the matched model and its curves by
`match_wt` itself, with no setting to change.

Because its subject is the outcome, it needs to be told where the score
is:

``` r

MODEL_SET <- "treatment-propensity"   # the propensity job's <subject>-<type>
TIME      <- "iv_dead"
EVENT     <- "dead"
```

It checks the score bundle’s SHA-256 against the one `cm-match` recorded
with `match_set`, and its scores against `match_set$ps`, and stops on
either difference. Two propensity models can score the same patients,
and their IDs would line up just the same, so a wrong `MODEL_SET` is
caught here rather than published.

A second outcome is a second `cm-cox` job, scaffolded with that outcome
as its subject.

## Provenance: what joins one job to the next

Each job records what it read, checks what it was handed, and says both
in its report. The mechanisms every job shares, the dataset read, the
lineage carried in a saved file, the cache keys and the report’s “About
this run” table, are described in [the fit and explain
pipeline](https://ehrlinger.github.io/hvtiRtemplates/articles/pipeline-fit-explain.html#provenance-how-each-report-knows-where-it-came-from).
This chain adds three links of its own.

**The score bundle carries its lineage.** `lm-propensity_binary`
attaches to its bundle the dataset version it read and the rows it kept.
`cm-match` and `lp-mirror` read the bundle through the same checked
reader as every other handoff: hashed before and after, refused without
a lineage, and refused in a final render if it was built from
unregistered data. `cm-match` then reads the data again as the
propensity job read it, and stops unless the rows, the patients and a
hash of the kept `KEY` values all match the bundle’s record.

**The match becomes a registered dataset.** `match_set` is not a handoff
file but a dataset, and the `REGISTER` gate is its provenance. The draft
render writes the file and prints its SHA-256; the registering render
registers it only if the draft report beside the job names that same
hash, and only if the match checks ran. Registration records the
datasets the match derives from. From then on `dc-stddiff`, `lp-mirror`
and `cm-cox` read `match_set` as they would any registered dataset: by
version, verified against the manifest, and named with its version in
their reports.

**The match records the score it was made on.** `cm-match` stores on
`match_set` the bundle’s file name, the SHA-256 of its bytes and the
estimand its weights answer. Patient IDs cannot show which model made a
match, because two propensity models score the same patients. `cm-cox`
compares the bytes instead: it stops if the bundle it was pointed at is
not the one the match was made on, or if the record is missing or
altered.

In each report’s “About this run” table, the score bundle appears as an
upstream handoff, with the set it was saved in and the dataset version
it was built from, and `match_set` appears as a dataset with its version
and hash. Together they say which score and which match a hazard ratio
came from.

## When something upstream changes

A change to the propensity model changes everything after it. Refit the
score, then rerun `cm-match` through both renders, then the jobs after
it. `cm-cox` refuses a `match_set` made on a different score, so the one
mistake that would otherwise go unseen, an outcome model on a stale
match, stops the render instead.
