# Design: the `dc-general` converter for `migrate_job()`

2026-12-12. `dc.general` is the largest descriptive group without a converter: 1,162 jobs in 763
studies in the 2026-08-27 corpus census, not counting the `tp.*` template copies. The four
other descriptive converters (`dc-tables`, `dc-gfup`, `dc-trends`, `dc-eda`) set the pattern.

## What a `dc.general` SAS job is

The SAS template, `tp.dc.general.sas`, reads the study dataset (`data built; set library.built;`),
runs `%inc vars; %vars;`, prints `proc contents` and `proc means`, and then defines three
macros whose variable lists the author fills in under `/* Demographic */`-style banners:

```
%macro freq;  proc freq data=built; tables /* Heading */ a b /* Heading */ c ; run; %mend;
%macro cdfs;  proc univariate freq data=built; id ccfid; var /* Heading */ x y ; run; %mend;
%macro corr;  proc corr nosimple rank data=built; var /* Heading */ x y ; run; %mend;
```

The template never calls the macros. A job that wants a section adds `%freq;`, `%cdfs;` or
`%corr;`, or removes the macro wrapper. The template also carries worked examples of binomial
confidence intervals (`no_hdth=1-hdeath`, `data observed; ... datalines;`).

## What the jobs look like

Twelve jobs from twelve studies were read on 2026-12-12, skipping `templates/` folders. They
were read only, and nothing was run against the share.

- **Half keep the skeleton.** Six of twelve have the banner-grouped lists: five inside the
  macros and one with the PROCs bare. The other six kept only the header and the `SET`. They
  hold ad hoc work: crosstabs, `by` groups, `proc print` checks, an XPORT export.
- **Defining a macro is not running it.** Five jobs define `%macro freq` and `%macro cdfs`, and
  only two call them. One more calls them in comments only (`* %freq;`). One leaves `%macro freq`
  without its `%mend`, so everything after it is inside a macro that never runs. **No job calls
  `%corr`.**
- **Lists.** Every skeleton `TABLES` list is one-way names under banners, with no options after
  `/`. Every `VAR` list is names under banners. Empty banners are common, since the template
  ships ten of them. `:` prefix lists and crosstabs appear only in the ad hoc PROCs.
- **Defects the converter must not hide.** One job's banner `/* Non-cardiac comorbidity *` is
  never closed. SAS reads it as running to the next `*/` and drops about ten variables. Another
  job runs two names together in a `VAR` list.
- **Data.** Eight jobs `SET library.built`, and four a different member. Five subset rows (`where`,
  `if`, a `first.ccfid` dedup). Nine run `%vars`, two of them with parameters.

## What the converter fills

| choice | from the SAS | migrated |
|---|---|---|
| `DATASET` | the one `SET <libref>.<member>` that makes the data set the PROCs read | when the member names a registered dataset, as `dc-tables` matches it (`.dc_tables_dataset()`) |
| `CATEGORICAL` | the skeleton `PROC FREQ`'s `TABLES` list, by banner | when the PROC ran |
| `CONTINUOUS` | the skeleton `PROC UNIVARIATE`'s `VAR` list, by banner | when the PROC ran |
| `CORR_VARS` | the `PROC CORR`'s `VAR` list, banners dropped | when the PROC ran. When no `PROC CORR` ran and another section filled, `character()` with an `EDIT:` marker, since the template's default would draw a sweep SAS never printed |
| `ID_COL` | `id ccfid` | never. It stays `NULL`, and the report says why: the report shows no identifier |
| `ANALYSIS_SET`, `WHERE`, `ID`, `KEY`, `GROUP` | | never. They keep the template's defaults |

A **skeleton PROC** is a `PROC FREQ` whose `TABLES` list opens with a `/* banner */`, a
`PROC UNIVARIATE` whose `VAR` list does, or any `PROC CORR`. A `TABLES` or `VAR` list that opens
with a name is ad hoc work, not the skeleton, and is listed for review with the other PROCs. A PROC **ran** when it is outside
every macro or inside a macro that runs. A macro runs when open code calls it after its `%mend`,
or when a macro that runs calls it, so a wrapper macro and a call with arguments count. A call
in a comment is not a call. A job whose running code has `%IF`, `%DO` or `%GOTO` decides at run
time what SAS sees, so it fills no section and leaves `DATASET` unresolved.

A filled section is the PROC's list as SAS read it. Each banner becomes a group heading, in
order; a boxed banner, `/**** Demography ****/`, is read for its words. A banner with no names after it is dropped, as SAS printed nothing for it. Two banners
with one name are merged. A name repeated in a section is kept at its first place. Names are
lowercased.

A filled section loses its template `EDIT:` marker. It gains a new one when the registered
data cannot confirm the list: a name not in the data (made by `%vars` or a DATA step), a
continuous or correlated name that is not numeric there, a name that identifies patients (the
template stops on it, as `.no_values()` decides), a banner that reads as a variable commented
out (a lowercase plain name, or a column of the registered data), or no registered dataset to
check.

## Refusals

A refused section keeps its template text and its `EDIT:` marker. The report says why and gives
the source line. Each section is judged alone, so a refused `TABLES` list does not stop the
`VAR` lists.

- **No skeleton PROC that ran.** A list defined in a macro the job never calls is reported as
  "defined, never run". It is not carried over: SAS printed nothing for it.
- **More than one skeleton PROC** that ran for the same section.
- **A list the converter cannot read exactly:** a term that is not a plain name (`a*b`, `x:`, `a--b`, `x1-x5`, `&mvar`,
  `_all_`, `_numeric_`, `_character_`), a banner that spans lines (the unclosed-banner defect above), a banner with
  no letters or digits (a box rule, `/********/`), or two banners whose output labels, their letters and digits,
  are the same (`Core health` and `Core - health`), which would stop the render. A banner never closed turns the rest
  of the job into comment, so nothing after it fills.
- **A PROC option or statement the template does not reproduce.** For `PROC FREQ`, only
  `DATA=` is accepted, with `missprint` and `nocum` after `/`; a `VAR` list takes no `/` options. For `PROC UNIVARIATE`, only
  `DATA=` and `FREQ`, with `ID` and `VAR` statements. For `PROC CORR`, only `DATA=`,
  `NOSIMPLE` and `RANK`, with `VAR`. Any other option or statement (`BY`, `CLASS`, `WEIGHT`,
  `WHERE`, a second `TABLES`) refuses the section.
- **`DATASET`** is left as `NA_character_` with an `EDIT:` marker when there is not exactly one
  `SET <libref>.<member>`, when the libref is not `LIBRARY`, when no `LIBNAME LIBRARY` runs, or
  when one names a folder other than the study's datasets folder (a relative path must resolve
  from the job's folder to `<root>/datasets`; a server path must end in `<study folder>/datasets`), when a PROC reads another data set (`DATA=`, or no `DATA=`, which
  reads the last data set made), or when the member
  matches no registered dataset.
- **A job that changes the data.** Any other statement of the DATA step that makes the data
  set (a macro call or `%let` inside it does not end the step), a later DATA step that writes it
  (`data scratch built;`, `data work.built;`, or one whose outputs cannot be read), a PROC that
  writes it in place (`PROC SORT` with no `OUT=`, an `OUT=` or `BASE=` naming it, `PROC SQL`,
  `DATASETS` or `APPEND` naming it), `%vars`, `%inc` or `%include`, or `OPTIONS OBS=` or
  `FIRSTOBS=` gives the data region an `EDIT:` marker. A `filename` line alone does not. The R job reads the registered
  dataset as it stands, so a SAS subset (`where`, `if`, a `first.` dedup) or derivation is not
  reproduced. The statements are listed for review.

## What is listed and ignored

- `proc contents` and the template's `proc means` with no further statements, each naming the
  cohort in `DATA=`, are translated. With another or no `DATA=` they are listed for review.
  The job's "Overall statistics" section prints both.
- Anything else that ran is unresolved and listed with its line: ad hoc `PROC`s, the binomial
  confidence-interval examples, `proc print`. Inline `datalines` are withheld, as in every SAS
  converter.
- Global statements (`options`, `libname`, `title`, `footnote`, `run`, `quit`, `%let`, `%macro`,
  `%mend`), comments, and statements inside a macro the job never calls are ignored.

A banner's text is a SAS comment, and a report quotes no comment text. A translated row
therefore names a section and its variables, not its headings. The headings go into the job.
The one exception is a banner that reads as a variable name, which the report names so it can
be checked. A refusal's reason is fixed text and never quotes the source: the report masks the
quoted line, not the reason.

## Template change

`dc-general.qmd` gains four marker pairs: `dc-general-data` around `DATASET`, and
`dc-general-categorical`, `dc-general-continuous` and `dc-general-corr` around each setting with
its `EDIT:` comment. `ID_COL` and `GROUP` stay outside.

## Tests

The tests use synthetic SAS only. A skeleton job with the macros called fills every section,
and the migrated job's choice and data chunks run against the fixture study. A macro defined but
never called, or called in a comment only, leaves its section's marker. A missing `%mend` leaves
every later section's marker. A banner spanning lines, a box rule, `_all_`, a `/ missing`
option, two banners sharing a label, a crosstab, a `:` list and a `BY` statement each refuse
their section; `/ nocum` and `/ missprint` do not, and a `VAR` list with either does. An unclosed
banner fills nothing after it. A call before its definition runs nothing, a wrapper and an
empty argument list run, and `%IF` fills nothing. A second skeleton PROC for a section refuses
it. When no `PROC CORR` ran, `CORR_VARS` is empty and marked. An identifier and a banner that
reads as a variable each keep a marker. Bare PROCs migrate. A name missing from
the registered data keeps a marker. A subsetting DATA step, `%include`, a macro call inside the
DATA step, `OPTIONS OBS=`, an in-place `PROC SORT NODUPKEY` and a later `data scratch work.built`
each mark the data region; another libref leaves `DATASET` unresolved, and `PROC CONTENTS` of
another data set is listed for review. An ad hoc job
fills nothing.

## `upgrade_job()` and new markers

`upgrade_job()` reads a comment line above a choice as the study's own when it appears in no
archived text of the template (`inst/extdata/template-history.rds`) and not in the template's
block above that choice. A marker pair added to a template is in no archived text until the next
bump rebuilds the archive. Before this change, a `dc-general` job scaffolded from `main` was
rewritten with each `# MIGRATE-END` line moved below the next choice's comment. `.upgrade_lines()`
now never carries a `# MIGRATE-BEGIN` or `# MIGRATE-END` line as the study's: the current template
places its own.
