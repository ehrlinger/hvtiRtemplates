# Read a job's data, keep its rows, and record what was done

The shared data step of every analysis template. It reads a registered
dataset (or an hvtiRdatabuild analysis set), resolves the patient
identifier, drops the medical record number columns, keeps the rows
`where` selects and checks that rows are unique on `key_cols`.

## Usage

``` r
read_job_data(
  cfg,
  dataset = "study",
  analysis_set = NULL,
  where = NULL,
  id_col,
  key_cols = NULL,
  join = NULL,
  join_cols = NULL,
  reduce = NULL,
  join_key_cols = NULL,
  one_row_per_patient = FALSE,
  imputation_col = NULL,
  whole_patients = FALSE,
  keep_unjoined = NULL,
  vars = NULL,
  id,
  key,
  join_vars,
  join_key,
  imputation
)
```

## Arguments

- cfg:

  Study configuration, from
  [`hvtiRutilities::study_config()`](https://ehrlinger.github.io/hvtiRutilities/reference/study_config.html).

- dataset:

  Name of a dataset registered in `_study.yml`; `"built"` and `"study"`
  both name the study dataset, and the selection records `"study"`. A
  file name with its extension, such as `"match_set.rds"`, reads that
  file from the study's datasets folder without registering it, in any
  format
  [`hvtiRutilities::read_clinical_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/read_clinical_data.html)
  reads (`.rda` and `.RData` from hvtiRutilities 1.5.27). The job runs,
  as a **draft**: the render warns, the data table and "About this run"
  say the data are unregistered and give the
  [`hvtiRutilities::register_data()`](https://ehrlinger.github.io/hvtiRutilities/reference/register_data.html)
  call that fixes it, and a final render downstream refuses a hand-off
  saved from these rows. Register the file before a result leaves the
  study: until then nothing checks that a rebuilt file is the one the
  numbers came from.

- analysis_set:

  Name of an analysis set written by
  [`hvtiRdatabuild::write_analysis_set()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/write_analysis_set.html),
  or `NULL` to read `dataset` whole. Analysis sets derive from the study
  dataset only.

- where:

  Rows to keep: `NULL`, one condition from
  [`quote()`](https://rdrr.io/r/base/substitute.html), or a list from
  [`rlang::exprs()`](https://rlang.r-lib.org/reference/defusing-advanced.html),
  all of which must hold. Conditions follow
  [`dplyr::filter()`](https://dplyr.tidyverse.org/reference/filter.html):
  a row where a condition is `NA` is dropped. A value from outside the
  data, written `.env$min_age` or as a name that is not a column, is
  fixed into the condition when the data are read, so the recorded
  condition rebuilds the same rows wherever it runs. Only a plain name
  and `.env$x` are fixed in; `x$y` and `x@y` are kept as written, and a
  name for a function stays a name. Such a value must be a vector,
  `NULL`, a symbol or a call; a data frame, list, environment or S4
  object stops, since it would be saved whole. A condition that mentions
  the `id_col` column, a column named `MRN` or `eMRN` (ignoring case),
  or an SSN or `masterid` column dropped below, in this dataset or a
  joined one, directly or as `.data$x` or `.data[["x"]]`, stops before
  any row is filtered, because each condition is saved, values included,
  in the job's output. Exclude those patients in the dataset build, or
  with an hvtiRdatabuild analysis set, instead. A value from outside the
  data is fixed in before this check, so `.data[[nm]]` is judged by the
  column `nm` names. A column reached any other way, as by
  `.data[[paste0(...)]]` or a string lookup such as
  [`get()`](https://rdrr.io/r/base/get.html), stops too, since it cannot
  be known. A function bound to such a lookup under another name is read
  as that lookup. Values are checked as well as names, after every name
  check: the check covers literal values (including a vector fixed in
  from outside) of five or more characters that equal a value of the
  identifier, `MRN`, `eMRN`, SSN or `masterid` columns in the data, and
  folds only arithmetic, [`c()`](https://rdrr.io/r/base/c.html),
  `paste`/`paste0` and numeric or character coercion of constants (such
  as `4730000000 + 1`) to check their result. So a wrapper function or a
  copy of the identifier under another name is caught when it is
  compared with such a value. The check never calls any other function:
  a value produced by any other call, or computed from a data column, as
  in `id2 / 2 != 2365000000.5`, is not checked. A threshold that happens
  to equal a patient's identifier is refused too, and the message says
  so; numbers are compared as whole numbers where they are whole, and
  `NA` never matches. Thresholds shorter than five characters, such as
  1, 18 or 2015, are not checked, so a study keyed on shorter
  identifiers relies on the name checks.

- id_col:

  The patient identifier column. It has no default: leaving it out
  warns, for one release, and reads `"ccfid"`. When it is `"ccfid"` and
  absent, `MRN` and then `eMRN` are used.

- key_cols:

  Columns that make a row unique. `NULL` (the default) uses the key
  registered for `dataset`, and `id_col`, one row per patient, when none
  is registered. Add a visit time or date for repeated measures. A key
  that differs from the registered one is noted in the record. Templates
  pass their `KEY`, a study choice the analyst reviews, so the default
  serves a direct call. With `join`, the cohort must be one row per
  patient. A key of cohort columns is checked on the cohort, and the
  result is keyed as `reduce` says; a key that names a joined column,
  such as a visit time only the joined dataset carries, is checked on
  the joined rows and keys the result.

- join:

  Name of one registered ancillary dataset (such as echoes or labs) to
  join to the cohort on `id_col`, or `NULL`. The cohort, `dataset` or
  `analysis_set`, decides the patients: joined records of other patients
  are dropped and counted, and a cohort patient with no joined record is
  kept or counted, as `keep_unjoined` says. A dataset registered with a
  `kind` other than `"ancillary"` is refused.

- join_cols:

  Cohort columns each joined row carries, the `id_col` always among
  them; `NULL` carries all of them. A column both datasets have stops,
  so list only the cohort columns the job needs.

- reduce:

  `NULL` keeps one row per joined record, keyed on the joined dataset's
  key. `list(rule = "first", by = "echo_date")` keeps one row per cohort
  patient (per operation when `id_col` is `"ccfidu"`), keyed on
  `id_col`: the record with the smallest `by` (`"first"`), the largest
  (`"last"`), or the one nearest a cohort column (`rule = "nearest"`
  with `to = "dt_surg"`). A patient with no record keeps the row with
  the joined columns missing. `by` may name several columns, such as
  `c("echo_date", "echo_seq")`: each later one breaks a tie on those
  before it, in the same direction, and a missing tie-break value loses
  the tie. Records with no value in the first `by` column are left out
  and counted, and a patient whose chosen record still ties with another
  stops the read, since picking one would be a hidden choice.

- join_key_cols:

  Columns that make the joined dataset's rows unique, overriding its
  registered key. A join needs one or the other.

- one_row_per_patient:

  `TRUE` for a job that models one row per patient, such as a hazard,
  logistic or random forest fit. Such a job stops on a long `join`,
  keyed on more than `id_col`, without `reduce`, before any data are
  read, since it would count every joined record as a patient; a wide
  join, keyed on `id_col` alone, adds columns and is allowed. It also
  stops on rows kept that repeat a patient, as a dataset of repeated
  records read whole would, after the rows are selected. `FALSE`, the
  default, accepts the long form, as descriptive jobs and jobs that
  model repeated measures need.

- imputation_col:

  `NULL`, the default, or the name of the column that numbers the
  imputations of stacked multiple imputations, one row per patient per
  imputation. With `one_row_per_patient = TRUE` the rows are then
  counted within each imputation, so a patient who appears once in every
  imputation passes, and one who appears twice in the same imputation
  still stops the read. The column must be in the data read, and in
  `key_cols` for the rows to be unique. It is matched ignoring case, as
  `key_cols` is. It must hold no missing value and must not be the
  patient identifier. The record says how many imputations the rows
  hold. It is not inferred from `key_cols`, since a visit column in
  `key_cols` makes a long dataset, not an imputation.

- whole_patients:

  `TRUE` for a job that models intervals of a patient's follow-up, such
  as a random hazard forest on counting-process rows. With a `where`, it
  stops when a patient kept by `where` lost some of their rows but not
  all, since that shortens follow-up without a word. An `analysis_set`
  is not checked: one that selects intervals rather than patients
  shortens follow-up unnoticed. `FALSE`, the default, checks nothing.

- keep_unjoined:

  With `join` and no `reduce`, what becomes of a cohort patient who has
  no joined record. `NULL`, the default, decides by the join's type. A
  wide join, whose key is `id_col` alone (one row per patient, such as
  an age file), keeps the patient as one row with the joined columns
  missing, so it adds columns and loses no one. A long join, of repeated
  records such as echoes, leaves the patient out, since its rows are the
  records. `TRUE` or `FALSE` overrides either. Patients left out are
  counted in the data table and returned as `unjoined`. When `id_col` is
  `"ccfidu"`, all of this is per operation, not per patient. With
  `reduce`, every cohort patient, or operation, keeps one row either
  way. When patients are left out the read also warns, with class
  `hvtiRtemplates_unjoined`, so a rendered report says how many.

- vars:

  `NULL`, the default, or the names of functions in the study's `R/`
  (the pieces of its `R/vars.R`), run in order on the whole study
  dataset after the identifiers are dropped and before any `join` or
  `where`, as SAS runs `%vars` before it subsets. An aggregate a piece
  computes, such as a screening mean, therefore sees every built row
  whatever rows the job keeps. With `analysis_set`, the pieces run on
  the whole study dataset as well, and the columns they write are
  carried onto the set's rows by the study's key, which the set must
  keep. A piece takes the data and returns it, and writes only through
  actions that record what they did in the data's `"vars_actions"`
  attribute, such as
  [`hvtiRdatabuild::transform_ln()`](https://ehrlinger.github.io/hvtiRdatabuild/reference/transform_ln.html):
  it may add the columns its record names in `into` and fill missing
  values of those it names in `fills`, and stops if it adds or removes
  rows, adds or removes any other column, or changes any other value.
  Names, not functions, so a downstream job can replay them.

- id, key, join_vars, join_key, imputation:

  Deprecated: the old names of `id_col`, `key_cols`, `join_cols`,
  `join_key_cols` and `imputation_col`. They work, with a warning, for
  one more release; giving an old name with its new one is an error.

## Value

A list:

- `data`, the selected rows, each column named in the study's
  `labels_overrides.yml` carrying that label;

- `record`, a data frame of `step` and `value` to print, whose
  `"selection"` attribute holds the settings used. Its `"Source"` row
  names the file read, the dated version for a dataset registered as
  one. When the dataset's source has been rebuilt since it was
  registered, the registered version is read and a final `"Note"` row
  says so, naming
  [`hvtiRutilities::update_manifest()`](https://ehrlinger.github.io/hvtiRutilities/reference/update_manifest.html),
  the call that registers the new file. A stale analysis set read in a
  draft gets a `"Note"` row the same way. With `join`, rows name the
  joined dataset and the rows read from it, count its records outside
  the cohort and the cohort patients with none, and name the reduction.
  The counts say operations rather than patients when `id_col` is
  `"ccfidu"`. When the study has a `labels_overrides.yml` beside
  `_study.yml`, a `"Labels"` row counts the columns it labeled;

- `provenance`, the read's provenance record;

- `provenance_join`, the joined dataset's provenance record, naming the
  version read, or `NULL` without `join`;

- `attrition`, an analysis set's per-rule attrition table, or `NULL` for
  a dataset read whole;

- `unjoined`, the number of cohort patients (operations when `id_col` is
  `"ccfidu"`) left out for having no joined record, 0 when none were, or
  `NULL` without `join`.

The `"selection"` attribute is a list that a job saves in its hand-off,
so a downstream job can rebuild the same rows:

- `dataset`, with `"built"` recorded as `"study"`, and `analysis_set`,
  as given;

- `where`, the exact text of each condition, values included, used to
  rebuild the rows; it stays inside the study and is never printed;

- `where_shown`, the same conditions as a report may show them, with the
  values of any condition on a `key_cols` column, or using `.data` or a
  string lookup, replaced;

- `id` and `key`, the resolved column names, the key being the joined
  result's when there is a join;

- `imputation`, the resolved name of the imputation column in the data's
  own spelling, present only when `imputation_col` was given, so a job
  can pass it on to a fit;

- `vars`, present only with `vars`: `pieces`, the names run; `actions`,
  each piece's action record; and `digest`, per piece a SHA-256 hash of
  the whole-build values it wrote, rows ordered by the key. A downstream
  job reruns the pieces and stops when either differs, so a changed
  piece cannot pass as the one the upstream fit used;

- `join`, `join_vars`, `reduce` and `join_key`, the join as read, with
  `join_vars`, `join_key` and `reduce`'s columns spelled as the data
  spell them and `reduce`'s fields in name order, so the same join
  written two ways records the same; and `cohort_key`, the cohort's own
  key. All five are present only with a join;

- `rows` and `patients`, the counts kept;

- `key_hash`, a SHA-256 hash of the kept `key_cols` values, with a join
  the joined dataset's key values too, so a downstream job can tell that
  it rebuilt the same patients, and with `reduce` the same chosen
  records, and not only the same counts.

## Details

Direct identifiers are dropped unless one is the identifier, from a
joined dataset too: columns named, ignoring case, `ccfid`, `MRN`,
`eMRN`, `masterid` (`masterid0`, `masterid1`), a Social Security number
(`ssn`, `soc_sec`, `social_security`, `pt_ssn`, or one with a source
qualifier such as `ssn_base` or `ssn_num_base`, unless every value is an
indicator's, as in a 0/1 `ssn_missing`), and, held as text, a patient
name (`name`, `first_name`, `pt_name`, `surname`) or contact details
(`address`, `street`, `phone`, `email`). Any other column whose values
are shaped like Social Security numbers is dropped too, and the record
notes it by name; a column named as a date or time is not read for that
shape. A KEY column is never dropped. The record lists every column
dropped. An explicit `id_col` or `key_cols` matches its column ignoring
case, because
[`hvtiRutilities::read_built()`](https://ehrlinger.github.io/hvtiRutilities/reference/read_built.html)
lowercases column names. Identifier, key and date values are not
printed: the record holds counts, and a `where` condition that mentions
a `key_cols` column, uses `.data` or calls a string lookup such as
[`get()`](https://rdrr.io/r/base/get.html) is shown, in the record and
in error messages, with its values replaced by `<value>`. So is a
condition on `id_col` in a selection saved before such conditions were
refused. Every setting is checked before the data are read, and `join`'s
registration too; only what needs the data, such as whether a column
exists, is checked after. With `join`, `where` applies to the joined
rows, so a condition may name a column from either dataset, though not a
cohort column `join_cols` leaves out; the joined dataset's identifier
values are refused in it as the cohort's are. With `reduce`, a condition
that names a column of the joined dataset filters its records before one
is chosen per patient, so `rule = "last"` with `echo_type == "TTE"`
keeps each patient's last such echo, and a patient left with no record
is counted as having none. The other conditions filter the reduced rows.
The data table shows them in that order; the selection records them as
written.

## Examples

``` r
# \donttest{
root <- file.path(tempdir(), "job-data-example")
dir.create(root)
hvtiRutilities::study_setup(root, "Example", 1L, adopt = TRUE, cleanup = FALSE, renv = FALSE)
#> Study: /tmp/Rtmp7cJ9kG/job-data-example
#> 
#> [x] _study.yml — study: Example
#> [ ] renv.lock — no renv.lock; set the study up with hvtiR::setup(study = "Example", study_tracker_id = 1L, root = "/tmp/Rtmp7cJ9kG/job-data-example", adopt = TRUE), run with no project open, not renv::init(). Adopting deletes tp.* files: see hvtiR's "Start here" first
#> [ ] manifest.yaml — no manifest.yaml; register_data() creates it
#> [ ] dataset — no default dataset registered; run register_data()
#> [ ] provenance — no .qmd/.Rmd sources found; 0 sidecars
#> 
#> 0 .R  |  0 .qmd/.Rmd  |  0 .sas  |  0 provenance sidecars
d <- data.frame(ccfid = 1:4, age = c(15, 40, 55, 70))
utils::write.csv(d, file.path(hvtiRutilities::study_dir("datasets", root), "built.csv"),
                 row.names = FALSE)
hvtiRutilities::register_data(root = root, file = "built.csv")
#> Study: /tmp/Rtmp7cJ9kG/job-data-example
#> 
#> [x] _study.yml — study: Example
#> [ ] renv.lock — no renv.lock; set the study up with hvtiR::setup(study = "Example", study_tracker_id = 1L, root = "/tmp/Rtmp7cJ9kG/job-data-example", adopt = TRUE), run with no project open, not renv::init(). Adopting deletes tp.* files: see hvtiR's "Start here" first
#> [x] manifest.yaml — 1 dataset entry verified by checksum
#> [x] dataset — built.csv, registered as built_20261231.parquet
#> [ ] provenance — no .qmd/.Rmd sources found; 0 sidecars
#> 
#> 0 .R  |  0 .qmd/.Rmd  |  0 .sas  |  0 provenance sidecars
cfg <- hvtiRutilities::study_config(start = root)
job <- read_job_data(cfg, id_col = "ccfid", where = quote(age >= 18))
job$record
#>                  step                                    value
#> 1              Source dataset `study` (built_20261231.parquet)
#> 2           Rows read                                        4
#> 3                  ID                                  `ccfid`
#> 4 Identifiers dropped                                     none
#> 5         `age >= 18`                                removed 1
#> 6           Rows kept                     3 rows on 3 patients
unlink(root, recursive = TRUE)
# }
```
