# Converters trust only the server library's macro

Date: 2026-12-02. Status: built on `fix/migrate-library-path`.

## The gap

The `lg` converter (#688) trusts a `FILENAME` or `%INC` only when it names the library's own
file in the server library, `/programs/apps/sas/macro.library/`. A review of #688 found that
the two older converters which read a library macro did not:

- `hs-setup` ignored any include whose path held `usmatchd` anywhere, in any directory, and then
  read the `%USMATCHD` call with the library's defaults.
- `ac` did not look at includes at all. It listed them for review and migrated the `%KAPLAN`
  calls with the library's defaults, even when the job brought in its own copy.

A study's copy of a macro may change a default or the calculation. A converter that reads the
call with the library's defaults then writes a choice nobody made, with no `EDIT:` marker to
say so.

## The rule

One helper in `R/migration-parse.R`, `.sas_macro_source(raw, macros, files, in_call)`, used by
`lg`, `hs-setup` and `ac`. It returns two flags per line.

- **`include`**: a line whose every statement brings in the library's file, or is
  `OPTIONS SOURCE2` or `NOSOURCE2`. Bringing it in means a `FILENAME` naming the library's file
  or the library directory, or an `%INC` of exactly one source: the library's path, a fileref so
  named, or members of the library directory's fileref that are all canonical files. The
  converters list it as ignored.
- **`study`**: anything, up to the last read call, after which the macro the calls run is not
  known to be the library's.
  - **any other `%INC`**, whatever its file is called. A file named after something else can
    still define `%KAPLAN`, and a path held in a macro variable cannot be read at all. This
    covers a copy in another directory, the library's older variants beside the canonical file
    (`usmatchd84.sas`, `kaplan_jr.sas`), a second source on a library `%INC`, and an `%INC`
    after `%THEN`;
  - a `%MACRO` definition of the macro;
  - a `FILENAME` that points a trusted fileref at another file, or clears it;
  - a `SASAUTOS=`, `MSTORED` or `SASMSTORE=` setting, which may find an autocall or compiled
    copy.

Statements are read across line breaks, not line by line, so an `%INC` split over two lines,
or one written after `%THEN`, is still seen. An `%INC` after the last call cannot change the
macro the calls ran, so it does not count; it is listed as unresolved like any other code.

The trusted files, with or without `.sas`, are the ones that define the canonical macro:

| converter | macros | library files |
|---|---|---|
| `lg` | `logit`, `logitgr` | `logit`, `logit.cases`, `logitgr` |
| `hs-setup` | `usmatchd` | `usmatchd` |
| `ac` | `kaplan` | `kaplan`, `kaplan.int` |

## What each converter does with `study`

Each leaves the job for review rather than converting it: the choices keep the template's
values and their `EDIT:` markers, the calls are listed as not migrated, and a report row says
why. `lg` and `hs-setup` already had a refusal path; `ac` gains one, which also takes the calls
out of the Translated section.

`lg` already refused any other `%INC` before its last call, as code that may derive a column; it
now gives the reason above instead.

## Tests

Each converter's test file drives a study copy by path, through a fileref, as a library
variant, as a member include, as a `%MACRO` definition and as `SASAUTOS=`, and asserts the
job is left for review; and asserts that the library's own file, by path and through a fileref,
is ignored and the call read. `ac` also drives a two-source `%INC`, a macro-variable path, a
file named after something else, an `%INC` after `%THEN`, one split over two lines, a member
list with a non-library member, a library-directory member include (trusted), and an `%INC`
after the last call (not counted). It also drives a library fileref reassigned to a study file
and `OPTIONS MSTORED SASMSTORE=`. Two local review rounds found the multi-source and
line-bound gaps in the first draft and the reassigned fileref and stored macros in the second.
Seventeen mutants of the helper and the call sites were all killed.
