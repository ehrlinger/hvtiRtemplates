# Migrate a legacy job into a supported analysis template

Reads a legacy source job and copies its deterministic choices into a
supported template. Writes the migrated job and an evidence report
beside it. Review the remaining `EDIT:` markers before rendering the
job.

## Usage

``` r
migrate_job(
  path,
  subject,
  type,
  prefix = NULL,
  qualifier = NULL,
  lst_path = NULL,
  log_path = NULL,
  reference_path = NULL,
  root = NULL,
  source,
  lst,
  log,
  reference,
  dir
)
```

## Arguments

- path:

  Path to one legacy source job, relative to the working directory or
  absolute.

- subject:

  Grouping topic for the new job's filename. It is a statistical
  endpoint only when the job analyses one; an endpoint-free job may use
  a topic such as `"cohort"`.

- type:

  Analysis-type field for the new job's filename.

- prefix:

  Template prefix, such as `"dc"`, or a template's full name, such as
  `"dc-tables"`, which carries its qualifier and leaves `qualifier`
  `NULL`. Read from the SAS filename when `NULL`. When given without
  `qualifier`, the qualifier is still read from the filename's second
  field if that field names one of this prefix's templates. A prefix
  with an unqualified template, such as `"ac"`, means that template: the
  second field is then the job's variable.

- qualifier:

  Template qualifier, such as `"tables"`. Read from the SAS filename
  when `NULL`, except under a prefix with an unqualified template, as
  `prefix` says: `"ac.short.dead.sas"` is read as a full `ac` job. When
  given without `prefix`, the prefix is read from the filename and this
  qualifier is used. Filename fields must match `[A-Za-z0-9_]+`.

- lst_path:

  Optional path to a SAS listing, relative to the working directory or
  absolute. Defaults to the same-named file beside `path` when present.

- log_path:

  Optional path to a SAS log, relative to the working directory or
  absolute. Defaults to the same-named file beside `path` when present.

- reference_path:

  Optional vector of paths to output references, such as RTF or DOCX
  files, relative to the working directory or absolute. They record
  comparison targets, not analysis choices.

- root:

  Any directory in the study, used only to locate the study root.
  Defaults to the directory of `path`.

- source, lst, log, reference, dir:

  Deprecated: the old names of `path`, `lst_path`, `log_path`,
  `reference_path` and `root`. They work, with a warning, for one more
  release; giving an old name with its new one is an error.

## Value

The migrated job path, invisibly. The report is written beside it, and
one line says what was carried: the items translated and unresolved, the
`EDIT:` markers left in the job and its runner, and the report to read.
`options(hvti.quiet = TRUE)` silences that line.

## Details

A converter is available for `dc-tables`, `dc-gfup`, `dc-trends`,
`dc-eda`, `dc-general`, `dc-stddiff`, `ac`, `hz`, `hm`, `hp`,
`hs-setup`, `bd`, the six `lm` model templates, the two `rm` templates,
`mm`, `lg`, `bl`, `br`, `bc`, `bh` and `mi`, each interpreting its own
source choices; choices the interpreter does not recognize remain for
review. The `ac` converter reads the job's `%KAPLAN` calls and fills
`TIME` and `EVENT` (`INTERVAL=`, `EVENT=`), `STRATA` (`STRATIFY=`),
`CLEVEL`, `EVENT_ONLY` (`PEVENT=`), the reporting times when the calls
report at `REPINTS=`, and `DATASET` from `IN=` or the DATA step's one
plain `SET`. The DATA steps themselves are left for review. The `hz`
converter reads PROC HAZARD through
[`TemporalHazard::hzr_translate_sas()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_translate_sas.html)
(TemporalHazard 1.3.1 or later) and fills the phases, their fixed sets,
`theta0`, `TIME`, `EVENT` and an `LCENSOR` start. It leaves the response
of an `ICENSOR` job, and the whole model of a job with covariates,
`SELECTION`, `%repeat` or more than one PROC HAZARD block, for review,
and flags a `NOCONSERVE` fit and an `EVENT` count above 1 in the data.
The translator's reasons for what it could not carry can quote the
source, so they are written into the job, not the report. `PARMS` holds
PROC HAZARD's starting values, so `theta0` keeps an `EDIT:` marker to be
checked against the listing. A `%hazpred` nomogram printed from the fit
is listed as ignored, since the template draws its own at `HORIZONS`,
and its times are written beside an `EDIT:` marker for `HORIZONS`. The
`hm` converter finds the one PROC HAZARD `SELECTION` screen through the
same translator, passing over a `maxsteps=0` refit and a macro the file
never calls, and fills `SAS_JOB`, `SAS_MACRO`, `SHAPE_PARAMS`, the entry
and stay levels, the step limit and `DECILE_TIME` from `%deciles`. The
template reads the candidate lists from the SAS itself, so the
covariates' marker goes only when the screen offers them in `early` and
`late` blocks. The `hp` converter reads PROC HAZPRED's prediction grids
through
[`TemporalHazard::hzr_translate_sas()`](https://ehrlinger.github.io/TemporalHazard/reference/hzr_translate_sas.html)
(TemporalHazard 1.3.1 or later) and fills the reporting grid `years` and
the plotting horizon `t_max`, in the fit's time units. It leaves
`FIT_NAME` for review, since `INHAZ=` names a SAS dataset rather than an
`hz` fit, and writes the member it read into the job. Grids that
disagree, a grid the translator cannot build, `CLEVEL=` or `CLIMITS=`,
and a job reading more than one fitted model are left for review. The
`hs-setup` converter reads the job's `%USMATCHD` call and fills the age,
sex and race columns, `TABLE` and `SCALE`, taking the macro's defaults
for an omitted argument. `VINTAGE` and `HORIZONS` keep their `EDIT:`
markers: `%USMATCHD` takes no vintage. An `hs` SAS filename names no
qualifier, so pass `qualifier = "setup"`. The `bd` converter reads the
`if ... then delete` statements of the DATA step that reads the master
(`set <libref>.built`) into `EXCLUDE`, each written to give SAS's answer
for a missing value, which SAS compares as lower than every number. A
condition it cannot translate exactly stays in `EXCLUDE` as a comment
marked `EDIT:`. The reasons keep an `EDIT:` marker, since the SAS gives
none, and `MASTER`, `KEEP`, `COHORT` and the derive chunk are left for
review. The `lm` converter, for `lm-binary`, `lm-ordinal`, `lm-nominal`
and the three `lm-propensity_*` templates, reads one `PROC LOGISTIC` and
fills the response, `IMPUTATION` from `BY _IMPUTATION_`, and
`PREDICTORS` only when the `MODEL` lists plain column names with no
selection, `CLASS` term, weighting or derivation in the job, and no
macro variable in its options, `EFFECT` statement or `CLASS _ALL_`. A
PROC statement or statement made of a macro variable migrates nothing.
The levels keep their `EDIT:` markers, since `event=`, `ref=` and
`DESCENDING` name SAS formatted values. An `lm` SAS filename names no
qualifier, so pass one. The `rm` converter, for `rm-linear` and
`rm-balancing_continuous`, reads one `PROC REG` or `PROC GLM` as the
`lm` converter reads `PROC LOGISTIC`: it fills `OUTCOME` from the
`MODEL` response, `PREDICTORS` when the `MODEL` lists plain master
columns, and `IMPUTATION` from `BY _IMPUTATION_`. A response the job's
DATA step makes as [`log()`](https://rdrr.io/r/base/Log.html) of a
column, in one plain assignment in the dataset the fit reads, migrates
as that column with `RESPONSE_SCALE` `"log"`. Any other derived response
keeps its `EDIT:` marker. Pass the qualifier. The `mm` converter reads
`PROC MIXED` the same way, and fills `ID` from `SUBJECT=`, `TIME` and
`TIME_TERMS` from time transforms the DATA step makes in a few plain
forms (`1/(t+1)`, `log(t+1)`, `t**2`), `STRUCTURE` from each step's
`REPEATED` or `RANDOM` (steps that differ only there list each), and
`VISIT`, `SLOPE` and `METHOD`; a job that pools imputations migrates
nothing. When the fit names no AR(1) or UN `REPEATED` effect and no
`RANDOM` slope, `TIME`, `TIME_TERMS` and `PREDICTORS` are filled with an
`EDIT:` line each asking the author to confirm that `TIME` is the time.
The `lg` converter reads the job's `%LOGIT` and `%LOGITGR` calls and
fills `EVENT`, `LINK` (`COX=`), `TIME` (`INTERVAL=`, under `COX=1` only)
and the `name`, `kind` and `groups` of each covariate in `VARIABLES`,
taking the macros' defaults for an omitted argument. The window,
`INTERVAL`, and each covariate's chosen scale keep their `EDIT:`
markers. Calls that disagree, a Gompertz link, a `BY=` group, or a
covariate the job derives before calibrating migrate nothing. A template
with a companion runner (`bl`, `bh`, `br`, `bc`, `hm`) gets its runner
too, as from
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
written with the job and refused with it if either already exists. The
`hm` runner is written as the template ships it, with its `EDIT:`
markers; the `hm` converter fills the report only. The `bl` converter
reads the job's one `%BOOTREG` call into the runner's `OUTCOME` and
`POOL` (the model statement), `N_REP`, `SLE`, `SLS` and a positive
`SEED`, and `DATASET` as `ac` reads it, and into the report's
`EXPECT_BOOT`. A `PROC=` other than `LOGISTIC`, a selection the runner
does not offer, a test run or a candidate the DATA steps make migrates
nothing, or leaves the model's markers. The `br` converter is `bl`'s for
a `PROC=REG` call, which `bl` refuses, and ignores `ORDER=`, as the
macro does for any PROC but LOGISTIC. The `bc` converter is `bl`'s for a
`PROC=PHREG` call. It reads the model statement
`MODEL <time>*<event>(0) = <candidates>` into the runner's `TIME`,
`EVENT` and `POOL`, and refuses any censoring value but 0 alone. An
event the registered dataset does not hold as 0/1, or that holds no
event, leaves the model's markers, as does a time it holds negative for
some rows (PHREG leaves those rows out; `coxph()` keeps them). In `bl`,
`br` and `bc` alike, a column SAS names but R cannot use in the runner's
formula, such as `_time` or `repeat`, leaves the model's markers. The
report notes that PHREG's Breslow ties differ from `coxph()`'s Efron
ties, and that PHREG enters a term on the score test where the runner
enters it on the likelihood ratio. `BASE`, the term the report's spread
check watches, stays the author's. The `mi` converter reads one
`PROC MI` step, usually the one a study's `mult_imput.sas` wraps in
`%mult_imput`, into `DATASET` (`DATA=`), `M` (`NIMPUTE=`), `SEED`,
`GROUP_BY` (a single `BY` column) and, for an `FCS` step,
`METHOD = "mice"` and `MAXIT` (`NBITER=`). It splits the `VAR` list by
the registered dataset into `IMPUTE`, the columns with a missing value,
and `PREDICTORS`, the complete ones. A value taken from the macro's own
defaults keeps its marker, since a call can pass another. An MCMC step
keeps `METHOD`'s marker, and `TRANSFORM`, `MINIMUM=`, `MAXIMUM=` and
`ROUND=` are reported, not carried. The `bh` converter reads the job's
one `%HAZBOOT` call into the runner's `SLENTRY`, `SLSTAY`, `MAX_STEPS`
and a positive `SEED`, and into the report's `EXPECT_BOOT` and
`PHASE_OF`. The replicates per chunk stay the author's. The runner reads
its model from `hz.rds` and `hm-selection.rds`, so `%MACRO HMMODEL` is
listed for review, with the candidates it offered each phase as
TemporalHazard's translator reads them, for comparison with `hm`'s
selection runner. Start/stop rows (`_TVC=1`), a fraction of the rows, a
test run or a study copy of the macro migrates nothing. The `dc-general`
converter reads the `/* banner */`-grouped lists of the job's
`PROC FREQ` `TABLES`, `PROC UNIVARIATE` `VAR` and `PROC CORR` `VAR`
statements into `CATEGORICAL`, `CONTINUOUS` and `CORR_VARS`, one group
per banner, and `DATASET` from the one `SET library.<member>`. A PROC
inside `%macro freq`, `cdfs` or `corr` fills its section only when the
job calls the macro, since the SAS template defines them without calling
them; a job running `%IF` or `%DO` fills none. With no PROC CORR run,
`CORR_VARS` is empty and marked. `ID_COL` stays `NULL`. A list with an
option, statement or term the template does not reproduce keeps its
marker, and a DATA step, `%include`, `OPTIONS OBS=` or in-place PROC
that changes the data marks `DATASET`. The `dc-stddiff` converter reads
the job's `%std_dif`, `%stddiff`, `%stddiffci` or `%summarytable`
(`ASD=1`) calls into `GROUP`, the four variable lists, `MATCH`,
`WEIGHT`, `N_PERM` and `OUTCOMES`, by the rules each macro uses to reach
`%stddiff`'s arguments, including lists passed through a `%let` defined
once above the call. A `%std_dif` job's second call is the matched
comparison only when it reads the first call's data kept to
`where <column>=1`; `%std_dif`'s signs flip, since it printed group 0
minus group 1. Calls that disagree, a list SAS expands, or a call that
runs at the discretion of `%IF` or a macro keep the template's markers.
`DATASET`, `ANALYSIS_SET` and `WHERE` always stay marked, with the
statements that made the SAS job's data listed for review. Legacy EDA
reports migrate into `dc-eda` with
`SECTIONS <- c("continuous", "percent", "count")`, the pages they drew.
Naming a deprecated template warns and writes the job from its
replacement; the warning carries the catalog's note, which names any
other template the old one's output moved to. Naming a template by its
name before a rename, such as `dp-trends`, is an error naming the new
one, `dc-trends`; a legacy source whose own file name carries the old
name, such as `dp.trends.sas`, migrates into the renamed template
without a warning, since that name is not the caller's to change. A
template with no converter yet still migrates: it is scaffolded with
every `EDIT:` marker kept, the evidence travels with it, and the report
says the migration adapter is not yet available.

Relative `path`, `lst_path`, `log_path` and `reference_path` paths
resolve against the working directory, as in any R function; `root` only
locates the study root. Each file must exist, be readable and lie
beneath that root, and symbolic links are checked after resolution. The
evidence files are never modified. The report records whether the
listing and log were supplied, found beside the source, or not found.

The job uses the filename and study folder selected by
[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md).
Its report replaces the `.qmd` extension with `-migration.md` and
records study-relative evidence paths, SHA-256 checksums, the package
version, translated choices, unresolved choices, and ignored material.
Source text quoted in the report is masked, whichever converter ran:
string literal contents (R raw strings included), SAS and R comment
bodies, `%let` values (whole, even when a macro-quoting function such as
`%str()` holds a semicolon), `%put` text, unquoted `title` and
`footnote` text, and digit runs of five or more are replaced by
placeholders such as `"[string]"` or `[text]`, and Quarto or R Markdown
prose and YAML are withheld. Statement keywords, variable names and
operators remain. Absolute paths in any remaining text are redacted. The
job is not masked. SAS log errors leave a blocking `EDIT:` marker in the
generated job. Listings, RTF files and log messages may contain patient
observations. Their text is withheld; locations remain available for
local review. Logs retain severity, error codes and recognized aggregate
counts only.

Both outputs are prepared as temporary files beside their targets before
placement. Migration refuses to overwrite an existing target, checked
for each output immediately before it is placed. Outputs are placed by
hard link, which cannot replace an existing file; where the filesystem
refuses hard links, the prepared file is renamed into place after a
fresh check, so a concurrent writer landing between that check and the
rename can still be replaced. If placement fails, only the outputs this
call placed are removed, along with its temporary files.

## See also

[`add_job()`](https://ehrlinger.github.io/hvtiRtemplates/reference/add_job.md),
[`template_list()`](https://ehrlinger.github.io/hvtiRtemplates/reference/template_list.md)

## Examples

``` r
# \donttest{
root <- file.path(tempdir(), "migrate-job-example")
invisible(hvtiRutilities::study_setup(root, "Example", 1L, renv = FALSE))
# A legacy follow-up job; the template is read from its name, dc.gfup.
sas <- file.path(hvtiRutilities::study_dir("descriptive", root), "dc.gfup.sas")
writeLines(c("data followup;", "  set built;", "run;",
             "proc means data=followup; var iv_dead; by dead; run;"), sas)
job <- migrate_job(sas, subject = "cohort", type = "eda")
#> migrate_job(): dc.gfup carried 2 translated items, with 1 item unresolved and 27 EDIT: markers left; read dc.gfup.cohort.eda-migration.md.
basename(job)
#> [1] "dc.gfup.cohort.eda.qmd"

# The choices it translated into the new job ...
grep("^(EVENT|FOLLOWUP) <- ", readLines(job), value = TRUE)
#> [1] "EVENT <- \"dead\""          "FOLLOWUP <- c(\"iv_dead\")"

# ... and the report beside it, saying what was translated and what is left
# to review.
report <- readLines(sub("[.]qmd$", "-migration.md", job))
headings <- grep("^## ", report)
first <- which(report[headings] == "## Translated")
# The Translated section and the one after it, Unresolved.
report[headings[first]:(headings[first + 2L] - 1L)]
#> [1] "## Translated"                                                                                                  
#> [2] ""                                                                                                               
#> [3] "- line=4; text=var iv_dead;; reason=Declared follow-up fields; no interval derivation reproduced."              
#> [4] "- line=4; text=by dead;; reason=Leading BY field supplies event evidence; other sort fields do not filter data."
#> [5] ""                                                                                                               
#> [6] "## Unresolved"                                                                                                  
#> [7] ""                                                                                                               
#> [8] "- line=2; text=set built;; reason=study_config(): [absolute path]) after the default study dataset exists."     
#> [9] ""                                                                                                               
unlink(root, recursive = TRUE)
# }
```
