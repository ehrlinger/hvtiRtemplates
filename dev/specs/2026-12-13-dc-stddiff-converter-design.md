# Design: the `dc-stddiff` converter for `migrate_job()`

2026-12-13. `dc-stddiff` is the balance table. Its catalog row folds six legacy spellings
(`stddiff`, `std_dif`, `std_dif_all_bef-aft`, `stddiffci`, `stdcoef_diff`, `stddif_mtch_mtwt`)
into one template, and until now it had no converter: a migrated job was the plain scaffold with
every `EDIT:` marker kept.

## What the jobs look like

The 2026-08-27 corpus census lists SAS files whose names carry one of those spellings in 833
studies. Most are untouched copies of the SAS template `tp.dc.std_dif.sas`: of sixty files drawn
at random, one per study, fifty-five were the scaffold as shipped, still comparing the template's
own example group. The census marks such copies, so a second sample drew forty of the edited
files, one per study, from the 184 studies that have one. They were read only, on 2026-12-13,
skipping `templates/` folders, and nothing was run against the share.

| macro the job calls | jobs |
|---|---|
| `%std_dif`, the 2009 macro | 22 |
| `%summarytable` with `ASD=1` | 13 |
| `%stddiff`, the 2019 macro | 2 |
| none, or unreadable | 3 |

- **`%std_dif` jobs follow the scaffold.** Two calls with the same lists: the first on the cohort,
  the second after `data built; set built; where match=1;`, the matched comparison. The lists are
  written out in the call, often with variables switched off in `/* */` comments. `GROUPVALUE=`
  is `0 1` in every job read. The rows before the first call read `library.built`, merge the
  match flag with `%vars(match=1, matchds=...)`, and often keep a subgroup with `where`.
- **`%summarytable` jobs pass their lists through `%let`.** `CON1=&gaussian.`,
  `CAT1=&binary.` and so on, each defined once above the call. A job usually makes two or three
  calls: unadjusted (`PROPENMT=0`), matched (`PROPENMT=1, SUBSET=match`) and weighted
  (`WEIGHT=`). Arguments it does not use are commented out inside the call.
- **`%stddiff` jobs name the template's arguments directly**, `GAUSSIAN=`, `NONG_ORD=`,
  `BINARY=`, `CATG=`, `SUBSET=`, `WEIGHT=`.

## How each macro maps onto the template

The template's choices are named for `%stddiff`'s arguments, and the other two macros reach
`%stddiff`'s formulas by fixed rules, so every mapping below is read from the macro source, not
inferred from a job.

| template | `%stddiff` / `%stddiffci` | `%summarytable` | `%std_dif` |
|---|---|---|---|
| `GROUP` | `GROUP=` | `CLASS=` | `GROUP=` |
| `GAUSSIAN` | `GAUSSIAN=` | `CON1=` | `CONTINUOUS=` |
| `NONG_ORD` | `NONG_ORD=` | `CON2=`, `CON3=`, `ORD1=` | none, so `character()` |
| `BINARY` | `BINARY=` | `CAT1=` | `BINARY=` |
| `CATEGORICAL` | `CATG=` | `CAT2=` | none, so `character()` |
| `MATCH` | `SUBSET=` naming one column | `SUBSET=` naming one column, with `PROPENMT=1` | a second call on `where <column>=1` |
| `WEIGHT` | `WEIGHT=` | `WEIGHT=` | none, so `NULL` |
| `N_PERM` | `%stddiffci`'s `NPERM=`, else `0` | `NPERM=` with `ASDCI=1`, else `0` | `0` |
| `OUTCOMES` | `character()` | `character()` | `character()` |

- `%summarytable` calls `%stddiff` with `GAUSSIAN=&CON1.`, `NONG_ORD=&CON2. &CON3. &ORD1.`,
  `BINARY=&CAT1.` and `CATG=&CAT2.` (`summarytable.sas`, the `ASD=1` block).
- `%std_dif` computes every `CONTINUOUS=` variable as a mean over a pooled standard deviation,
  `%stddiff`'s Gaussian formula, so the list becomes `GAUSSIAN` as SAS computed it. A skewed or
  ordinal variable among them is the author's to move to `NONG_ORD`, as it always was.
- `%std_dif` printed group 0 minus group 1, the first `GROUPVALUE` minus the second. The template
  prints group 1 minus group 0, so the signs flip. The report says so on the call's line.
- `SUBSET=` is a `where` expression in both macros. A bare column name keeps the rows where it is
  true, which for a 0/1 column is the template's `MATCH`. In `%summarytable` the same `SUBSET=`
  also filters the whole table, so only a call with `PROPENMT=1` reads as the matched comparison.
- `GROUP_1` is `NULL` for a `%std_dif` call with `GROUPVALUE=0 1`, written or defaulted. The other
  macros do not say which level is group 1, so it keeps its marker.

## What the converter fills

`GROUP`, `GROUP_1`, the four variable lists, `MATCH`, `WEIGHT`, `N_PERM` (with `SEED` kept as
the template ships it) and `OUTCOMES`, each in its own `# MIGRATE-BEGIN/END` region. A region
the converter cannot fill is written exactly as the template has it, marker and all.

An argument is read only when, with its comments removed, it is a list of plain SAS names, or a
reference `&name` or `&name.` to a `%let` that is defined once in the job, outside any macro,
above the call, and that is itself a list of plain names. Names are lowercased, as SAS reads them.

Every call must agree on `GROUP` and on the four lists, as sets; the first call's order is kept.
Calls may then differ only in the comparison they make: unadjusted, matched or weighted.

## Refusals

Each leaves the template's text and marker in the regions it touches. The reasons are fixed
text, because the report masks source text but not reasons.

- **Lists or group.** A `%let` that a refused list read is reported as unresolved, not translated.
- **Lists or group, continued.** A list using a variable-list shortcut (`a--b`, `x1-x5`, `_all_`, `:`), a
  `&` reference to a name with no single open-code `%let`, a variable given two types, or calls
  that disagree on the group or the lists. These refuse `GROUP`, `GROUP_1` and the lists together.
- **`MATCH`.** A `SUBSET=` that is an expression rather than one column; a `%summarytable`
  `SUBSET=` without `PROPENMT=1`, or `PROPENMT=1` with no `SUBSET=` column, since its rows are then
  whatever `DATA=` holds; more than one matched column; a `%std_dif` job with more than
  two calls, or whose second call does not read a `data <in>; set <first call's in>; where
  <column>=1;` step written between the two calls and holding nothing else, or whose first call's
  data is rewritten between the calls.
- **`MATCH` and `WEIGHT`.** Calls that read different datasets (`DSN=`, `DATA=`), since which
  comparison each makes is then not in its arguments, and a call that is both matched and weighted.
- **`WEIGHT`.** More than one weight column, or a weight that is not one column. A refusal of
  `MATCH` alone leaves a readable weight filled.
- **`N_PERM`.** Calls asking for different permutation counts, or a count that is not a whole number.
- **`OUTCOMES`.** A `%summarytable` call with `MWOUTCOMES=1`: its lists are outcomes, not baseline
  variables, so the job refuses the lists too.
- **Mixed macros.** Calls to more than one of `%std_dif`, `%stddiff` (with `%stddiffci`) and
  `%summarytable` refuse the group, the lists and `MATCH`: their comparisons do not line up.
- **The whole job.** A supported call inside a `%macro` definition, `%if`/`%do` in open code,
  since what runs is then decided at run time; a call to another standardized-difference macro
  (`%std_dif_wt`, `%std_difma` and the like); or a call that shares a statement with another, for
  want of a semicolon, since where it ends cannot be read. A macro call needs no semicolon, so two
  calls in a row, or a call after a `run` with none, would otherwise read as one call. A `%summarytable` call without `ASD=1` makes no
  balance table and is listed as unresolved.

## What stays marked, always

`DATASET`, `ANALYSIS_SET` and `WHERE`. A SAS job reads `library.built`, merges the match flag
from a `gmatches` dataset through `%vars(match=1, ...)`, and keeps a subgroup with `where` or
`if ... then delete`. The R job reads a cm-match job's registered `match_set` instead, and
translating a SAS `where` to `dplyr::filter()` is not a rule. The converter lists every such
statement above the last call as unresolved, with its line, so the author can see what the SAS
job read. `THRESHOLD`, `MATCH_WEIGHT` and `N_BOOT` have no SAS argument and keep their template
values and markers.

## What is listed and ignored

Statements inside a `%macro` the job never calls, such as the `%macro skip; ... %mend;` that old
jobs wrap their job-control lines in, are ignored; those inside a macro it calls are unresolved.
A `%mend` is found at the end of the statement it closes, because those job-control lines carry
no semicolon and the `%mend` does not start its own statement.

Global statements (`libname`, `filename`, `options`, `title`, `footnote`, `%let`, `%put`, `ods`),
the `%include` of the macro itself, and every statement after the last call: the `out=` data
sets, merges and prints that format the SAS output, which the template's table and figure
replace. Presentation arguments of each call (`SIG=`, `OUT=`, `RTFFILE=`, `PAGE=`, `LIST=`,
`SORTBY=` and the like) are named in the call's translated row as not carried.

## Template change

Six marker pairs around the regions above. Nothing else in the template moves, so a job
scaffolded before this change upgrades without conflict outside the marker lines.

## Checked against the sample

The converter was run on local copies of the forty edited jobs, read from the share and deleted
afterwards. Thirty-seven had a supported call. The variable lists and `MATCH` filled in 28 of
them, `WEIGHT`, `N_PERM` and `OUTCOMES` in 35. Every refusal read was one the rules above intend:
a matched dataset built before the first call or from another source, calls that disagree, more
than two `%std_dif` calls, or a variable listed twice. The first run refused 25 jobs as calls
inside a macro; that was the `%macro skip` header above, now fixed and tested.

## Tests

Synthetic SAS only, with no study names or paths:

- the `%std_dif` scaffold shape, unadjusted plus matched, with a commented-out variable;
- `%summarytable` with `%let` lists and unadjusted, matched and weighted calls, and `ASDCI=1`;
- `%stddiff` and `%stddiffci` with literal lists;
- each refusal above leaves its region as the template ships it, and the job still parses;
- the generated job renders its study-choices chunk without error.
