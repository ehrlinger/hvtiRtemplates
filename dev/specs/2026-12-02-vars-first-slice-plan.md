# The first slice of `vars`: one action, end to end, checked against SAS

**Date:** 2026-12-02
**Status:** plan, not started.
**Implements:** `2026-10-14-bd-vars-action-items-design.md` (the design), sub-projects H and K,
for one action only. Read its sections 4, 5 and 10 first; this plan does not restate them.
**Reads with:** `vignettes/articles/vars-sas-to-r.qmd`, the guide for `vars.sas` users.
**Packages:** hvtiRdatabuild (the action), hvtiRtemplates (the hook, the `vars.R` template).

⚠️ No study, variable value or patient identifier appears here.

## 1. Why one action first

The design names fourteen actions. Building them one after another, each behind its own PR,
would settle the shared contract (the action record, refusing a second pass) by accident, in
whichever action happened to come first, and nothing would run in a job until the last one
landed. This plan builds **one action, the hook that runs it, and a comparison against a real
SAS study** before any second action. The second action then inherits a contract that has
already met real data.

The action is **`transform_ln()`**. It is the simplest action with arguments that matter
(scale and offset, design section 10, point 3), every study uses it, and SAS's output for it
is on disk to compare against.

## 2. Done when

1. `hvtiRdatabuild::transform_ln()` is released and tagged, with the action-record contract
   and the refusal documented once, for every later action to follow.
2. `read_job_data(vars = )` runs a study's `vars()` after the read and before `WHERE`, and
   "About this run" lists what it did.
3. A study's `R/vars.R` can be scaffolded from a template.
4. On the pilot study, R's `transform_ln()` reproduces every log-transformed column SAS's
   `vars` wrote, or each column that does not is explained: an R defect fixed, or a SAS
   defect recorded.

## 3. Decisions this slice needs, and when

| open item (design section 8) | needed by | recommendation |
|---|---|---|
| 6, how a job leaves out an action | step 3 | ✅ **Decided 2026-12-02: named pieces a job composes** (the guide's shape 1). The guide already keeps the mean fill (V7) out of `vars()` and has a screening job add it, which is shape 1 in all but name, and section 10 point 2 asks for exactly that: the mean fill skippable on its own. A `skip` argument would make step names an interface every job depends on |
| 4, idempotence tolerance | step 4 | **Decide from the pilot's numbers, not before.** The pilot's datasets are `.sas7bdat`, not XPORT, so doubles should survive exactly; measure the largest difference and set the tolerance from it |
| 7, imputation before or after transforms | not this slice | it bears on J1 only |

Item 6 was the only decision that blocked a step. John decided it on 2026-12-02, named pieces, so
no decision blocks any step of this slice.

## 4. The steps, in PR order

Each step is one pull request against `main` in the named repository, test first, with its
own `/code-review`. Steps 1 and 2 touch different repositories and can run at the same time;
step 3 follows 2; step 4 needs 1 and 2 merged and released.

### Step 1. `transform_ln()` and the contract (hvtiRdatabuild)

- **Read first:** the SAS `%ln` macro in `~/Documents/macro.library`, for the transform it
  applies, the name it gives the new column and the constants studies pass it. The R
  defaults are the macro's, so an adopted study agrees without arguments; none is invented.
- **Signature, working:** `transform_ln(d, col, scale = <macro default>, offset = <macro
  default>, into = <macro's naming>)`. Scale and offset are arguments, never computed from
  `d` (design section 10, point 3).
- **The action record:** appended to an attribute on the returned data frame, working name
  `"vars_actions"`, one list per action: the action, its input and output columns, its
  arguments, and how many values it set. An aggregate action (later ones) adds the statistics
  it used. The attribute is the whole contract between an action and the hook, so step 2 can
  be written against a stub before step 1 lands.
- **The refusal:** if `into` already exists, compare; equal within the tolerance does
  nothing more and records `"already present"`; different stops, naming the column and the
  number of rows that differ.
- **Tests:** the transform on known values; scale and offset honored; a non-positive input
  (what the macro does with it, copied, not chosen); the record's fields; the second pass on
  equal and on different values; a missing input column.
- **Release:** a patch bump and tag in hvtiRdatabuild, which is in a lower tier than
  hvtiRtemplates, so it is released first.

### Step 2. The hook (hvtiRtemplates)

- **Where it runs:** in `read_job_data()`, on the cohort's own rows **after identifiers are
  dropped and before any join or `WHERE`** (`R/job-data.R`, after `.drop_identifiers()`).
  Before the join, so an aggregate sees one row per built row and not the joined repeats;
  before `WHERE`, which is decision 5.
- **The argument:** `vars = NULL`, a function of one data frame returning one. `NULL` leaves
  the read exactly as it is today, and the selection record gains no field, so a selection
  saved before this compares identical, the convention `join` and `imputation` follow.
- **The record:** the actions move from the data's attribute into the selection record as
  `vars`, and the attribute is removed from the data. "About this run" prints one line per
  action.
- **Refused:** a `vars` that adds or removes rows (design rule 2, `vars` never filters), or
  returns something that is not a data frame. Both stop, saying which.
- **Tests,** with a stub `vars` and no dependency on hvtiRdatabuild: an aggregate computed by
  the stub sees every built row though `WHERE` keeps few; a join after `vars` carries its
  columns; the record round-trips; `vars = NULL` leaves the selection identical; the two
  refusals.

### Step 3. The study's `R/vars.R` (hvtiRtemplates)

- A template for the study file the guide shows, in the named-pieces shape item 6 settled:
  `vars_transforms()` holding the `transform_ln()` calls, `vars()`
  composing the pieces that exist, `EDIT:` on each study line.
- Read first how a study's `R/` is scaffolded today, and put the template where that code
  finds it.
- Update the guide: the `transform_ln()` example gains its constants, and "A design, not yet
  a package" says which part now is one.

### Step 4. The pilot (on lri, run by John)

- **The study:** one whose folder holds two dated `.sas7bdat` files, the build and the build
  with SAS's `vars` applied, the pair a 2026-12-02 analyst note pointed to. It is named in the
  lri script, not here. That pair is the oracle: run R's `vars()` on the first and compare with
  the second.
- **The script** goes in a folder under `/studies/general/_development`, never in the study
  folder and never run from the Mac. It reads both files, runs a `vars()` holding one
  `transform_ln()` call per log-transformed column the study's `vars.sas` makes, and writes a
  table per column: rows compared, rows differing, largest difference.
- **Read first:** the study's `vars.sas`, for its `%ln` calls and their constants, which the
  script copies.
- **The outcome:** each disagreeing column is an R defect (fixed in step 1's package and
  released again) or a SAS defect (recorded in the design's section 1 as the copy-paste
  findings are). The largest agreeing difference sets open item 4's tolerance.

## 5. What comes after, and what this plan leaves alone

Once step 4 agrees, each further action is one PR in hvtiRdatabuild, written to the contract
step 1 set and checked against the same pilot: the missing flags and the two fills next
(informative before mean, design section 10, point 4), then dummies, recode and dichotomize,
then the inverse and square transforms. The census (G) sets the order beyond that, and the
rules repository (I) waits for it. The stochastic jobs (L) and `bd`'s sections (M) do not
depend on this slice.
