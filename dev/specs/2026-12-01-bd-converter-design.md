# Design: the `bd` converter for `migrate_job()`

2026-12-01. First of phase 2 in the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`),
after the hazard chain: `hz`, `ac`, `hp`, `hm`, `hs-setup`. `bd` has the broadest SAS corpus of any
template, 1,094 studies.

## What a `bd` SAS job is

`dev/specs/2026-10-02-bd-build-job-design.md` §2.3 read the five SAS build jobs on the share,
all `datasets/bd.data.sas`. One skeleton recurs:

1. header macro variables, a `libname` to the study's datasets and one to a master;
2. a DATA step with `set <master>.built[_<date>]`;
3. a cohort, either joined from an external list (3 of 5) or cut with `if ... then delete`
   (2 of 5);
4. derived intervals, indicators and labels;
5. `data <library>.built`, then `proc contents` and `proc means`.

## What the SAS can say, and what it cannot

| choice | from the SAS | migrated |
|---|---|---|
| `EXCLUDE` | the master step's `if <condition> then delete;` statements, in order | the conditions, when they translate exactly; not the reasons |
| `MASTER` | `set <libref>.<member>` names the master member, often dated | no: the template reads a parquet snapshot, and the SAS names a SAS dataset. The job notes the member beside the marker |
| `KEEP` | nothing: the corpus keeps columns in a later `sas2r` step | no |
| `DATASET_ID` | `data <library>.built` names a SAS member, not a catalog ID | no |
| `COHORT`, `JOIN_BY` | a `proc import` path and a merge | no: the path is the share's, and the list is the author's to place |
| the derive chunk | the DATA step's assignments | no |

`EXCLUDE` is the one study choice the SAS determines, and it is the one a hand port most
often gets wrong, because of how SAS compares missing values.

## The rule that matters: SAS comparisons are never missing

In SAS a comparison is always true or false. A missing numeric value compares **lower than
every number**, so `if age < 18 then delete;` deletes every row with a missing age, and
`if age > 80 then delete;` keeps them. R's `age < 18` is `NA` for a missing age, and
`build_cohort()` keeps a row whose condition is `NA` (and counts it). A literal port
therefore silently **keeps** rows the SAS job deleted. The converter writes each comparison
so that it gives the SAS answer, `TRUE` or `FALSE`, for every row:

| SAS | R written |
|---|---|
| `x < v`, `x <= v`, `lt`, `le` | `is.na(x) \| x < v` (or `<=`) |
| `x > v`, `x >= v`, `gt`, `ge` | `!is.na(x) & x > v` (or `>=`) |
| `x = v`, `eq` | `x %in% v` |
| `x ne v` (`^=`, `~=`) | `!(x %in% v)` |
| `x = .` / `x ne .` | `is.na(x)` / `!is.na(x)` |
| `x = ' '` (a blank string, SAS's missing) | `x %in% c(NA, "")` |
| `x in (a, b)` / `not in` | `x %in% c(a, b)` / its negation |
| `missing(x)` | `is.na(x) \| x %in% ""` |
| `and`, `or`, `not`, `( )` | `&`, `\|`, `!`, `( )` |

A literal on the left is flipped (`18 > age` is `age < 18`). Mnemonic operators (`lt`,
`le`, `gt`, `ge`, `eq`) read as their symbols. Literals are numbers, quoted strings and date
literals (`'01JAN2000'd`, written `as.Date("2000-01-01")`). For a string literal only `=`,
`ne` and `in` translate: SAS's blank-padded ordering of strings has no exact R equivalent.
Column names are lowercased, as `read-master` lowercases the master's names. A string literal keeps its spacing exactly;
only whitespace outside quotes is collapsed.

Two assumptions hold the table exact. A special missing value (`.A` to `.Z`, `._`) arrives
in the parquet master as `NA` like any other, so `x = .`, which SAS answers FALSE for `.A`,
becomes `is.na(x)`: the snapshot cannot tell them apart. And a string column carries no
trailing blanks, which SAS ignores when it compares and R does not. A blank string inside an
`in` list is SAS's missing too, written `NA, ""`.

Anything else in a condition, such as arithmetic, a function other than `missing()`, a
macro variable, `first.`/`last.`, or a comparison of two columns, leaves **that rule**
untranslated. The job keeps it as a comment for the hand port, and the report gets a row.

## Rules

- **The master step.** The DATA step whose `SET` reads a member named `built` or
  `built_<date>` through a libref. Several such steps, or none, migrate nothing.
- **Only top-level `if <condition> then delete;`.** A delete inside `do; ... end;`, after
  `else`, or in a step other than the master step is left for review. A subsetting
  `if <condition>;` or a `where` is not translated in this version, and is reported.
- **Reasons are not migrated.** SAS gives none, and the report prints every reason, so a
  reason must be a category the author chooses. Each rule gets `"SAS rule <n>"` and the
  region keeps one `EDIT:` marker, "name each rule's reason". The SAS statement sits
  above its rule as a comment, so the translation can be checked against it.
- **Report rows.** Translated: the `if ... then delete` lines that became rules. Ignored:
  comments, `libname`, `proc contents`/`proc means` (the report replaces them). Everything
  else is unresolved, including the derivations. Reasons are fixed sentences and never
  quote the source. DATALINES records are withheld.
- **A rule the step's earlier statements change is not translated.** `EXCLUDE` runs on the
  master's columns before the derive chunk. A rule reading a column the step may change
  before it keeps its comment and `EDIT:` marker. That is an assignment or sum statement,
  under a condition too (`if flag = 1 then age = 10;`), a `RETAIN`, `INPUT`, `CALL`, `LENGTH`
  or `ATTRIB` naming it, or a `rename=`. Any array, any `RENAME` statement, or any dataset read other than the master
  (a second `SET`, `MERGE`, `UPDATE`, `MODIFY`), may change any column and holds every later
  rule. So does an `OUTPUT`, `RETURN`, `GOTO`, `LINK` or `STOP` before it. SAS automatic variables (`_N_`, `_ERROR_`) and names R
  reserves are refused.
- **DO depth** counts every opener: `do`, `select`, `then do`, `else do`, `otherwise do`,
  `when (...) do`, and iterative forms such as `then do i = 1 to n`.
- Code inside a `%MACRO` definition, a `%DO` block, or after `%THEN`/`%ELSE` is left for
  review, through the `ac` converter's `.ac_conditional()`, as `hs-setup` does.

## Template regions

- `bd-master`, the `MASTER` block: the marker stays, and a migrated job adds a line naming
  the SAS master member.
- `bd-exclude`, the `EXCLUDE` block with its comment.

## Not in scope

- `COHORT` joins, `KEEP`, `DATASET_ID` and the derive chunk.
- Subsetting `if` and `where`, which a later version can add with the same comparison table
  negated.

## Tests

Synthetic SAS only: a master step with several deletes, each operator, missing literals,
`in` lists, date literals, string literals, flipped comparisons, `and`/`or`/`not`; an
untranslatable rule beside translatable ones; no master step, two master steps; a delete
in a `do` block and in a macro; DATALINES. Each translated rule is also **evaluated** on a
small data frame with missing values and checked against the rows SAS would delete. Every
rule is checked by mutation.
