# dc-gfup: echo follow-up panels

Date: 2026-12-15. Status: **built 2026-12-16**, in hvtiPlotR 2.8.29 ([hvtiPlotR#285](https://github.com/ehrlinger/hvtiPlotR/pull/285)) and `dc-gfup` ([#842](https://github.com/ehrlinger/hvtiRtemplates/pull/842)). Review changed the build in places this design does not record: the echo output feeds the small-count notice, and the always-zero "Echoes matching no patient" row was dropped; #842's thread has the detail. Plan in `dev/plans/2026-12-15-dc-gfup-echo-followup-plan.md`.

## Why

The ST1303 aortic bioprosthesis durability report (Rajeswaran, 2026-12-14) and
the Aortic Valve Umbrella meeting of 2026-12-15 put echo follow-up ahead of every
other analysis: 20% of the cohort had no postoperative echo, the median last echo
fell 3.5 months after surgery, and 43% of the patients with an echo had only one. The
report drew this with three figures that no template or hvtiPlotR function draws:

- **3A**: each patient's last echo against the operation date, colored by
  eventual outcome (no event, death, reoperation), under the potential-follow-up
  diagonal.
- **3B, 4B**: percentage of potential follow-up, for echo and for explant,
  among patients alive with no event.
- **3C**: echoes per patient against the operation date, overall and by outcome.

`dc-gfup` draws event follow-up only. Its `ECHO` choice marks one echo per
patient as a gray tick on the death and event panels, which shows that a patient
had an echo but not how far echo follow-up reaches.

The decision, 2026-12-15: echo follow-up goes into `dc-gfup`, not a new job.
The meeting's complaint about "so many curves about the same thing" argues for
one job and one drawing function. `dc-eda` calls the same function.

## Scope

In:

1. The echo triangle (3A).
2. The percentage-of-potential-follow-up figure (3B, 4B), for every panel and
   for echo.
3. The echoes-per-patient figure (3C).

Out:

- **The follow-up worklist**, a file listing the patients to call (operated in
  2018 or earlier, alive with no event, two echoes or fewer). Deferred. When it
  comes, it writes identifiers to a file on the study share, never into the
  report.
- **Gradient spaghetti plots by outcome** (report 3E). These describe the
  measurement, not the follow-up, and belong in the longitudinal templates
  (`mm`, `nb-boostmtree_fit`). That is a separate design.
- **A reference line for the expected echo count** (one every one to two
  years) on 3C. Not added until a study asks for it.

## Approach

hvtiPlotR draws and the template wires. `hvtiPlotR::hv_followup_panels()` and
its plot method gain the three figures, and `dc-gfup` passes its choices
through. Rejected: drawing in the template with ggplot, which would split
`dc-gfup` from `dc-eda` again, the split that removing `dp-gfup` ended; and
moving the per-patient summaries into hvtiRutilities, three packages and two
release steps for summaries nothing else uses yet.

## 1. hvtiPlotR: `hv_followup_panels()`

### Echo input, both routes

- **Long.** The existing `echo =` argument, a data frame with one row per echo,
  and `echo_time_col =`, its interval in years from the operation. The long
  route draws every echo and derives the per-patient last echo and count.
- **Per patient.** `echo_time_col =` naming a column of `data`, as now, for the
  last echo. A new `echo_count_col =` names a column of `data` holding each
  patient's echo count.

When `echo` is given, `echo_time_col` names its column in `echo`, as it does
today. `echo_count_col` is ignored with the long route, with a warning, because
the count is derived.

### Outcome: `echo_by =`

`echo_by` names one entry of `events`. Each patient's outcome is that entry's
state, decided by its existing rules: an event counts only when it strictly
precedes death, and a tie between competing events goes to the first listed.
The outcome is no event, death, or the event's label (each label, for
competing events).

**Echoes strictly after the patient's event are dropped**, because an echo after
an explant measures the new valve. An echo on the event day is kept: it is the
last look at the old valve. The number dropped is `meta$n_echo_after_event`.
Echoes after death are not dropped; they cannot exist in valid data, and any
that do are counted in `meta$n_echo_after_death` with a warning rather than
hidden.

With `echo_by = NULL`, echo figures are drawn in one color and no echo is
dropped.

### Tables added to the object

- `tables$echo`: one row per patient with an echo, holding the last-echo
  interval, the echo count and the outcome.
- `tables$potential`: one row per censored patient per panel, plus the echo
  panel, holding recorded and potential follow-up and their ratio.

**Percentage of potential follow-up** is recorded follow-up divided by the
interval from the operation to the close date, times 100. For the echo panel,
recorded follow-up is the last-echo interval. It is computed for censored
patients only (alive with no event for an event panel; alive with no event of
the `echo_by` entry for the echo panel), because a death or an event ends
follow-up legitimately, and counting those patients would score good follow-up
as poor. Values above 100 come only from an echo or follow-up past the close
date. They are drawn where they fall, with a warning and the count in `meta`.

### Figures: `plot.hv_followup_panels()`

- **Echo triangle**: y is the last-echo interval, x the operation date, colors
  from `scale_color_hv()` by outcome, with the same diagonal and close date as
  the event panels. Drawn whenever echo input is given.
- **Potential follow-up**: `potential = TRUE` adds one figure per panel and one
  for echo, y from 0 to 100.
- **Echo count**: echoes per patient against the operation date, overall and
  faceted by outcome when `echo_by` is set. It needs the long route or
  `echo_count_col`.

### Errors

Every check runs before any figure is built, as the function's checks do now.

- `echo_by` naming no `events` entry stops and lists the entries.
- `echo_by` without echo input stops.
- The echo count figure requested with neither long echo data nor
  `echo_count_col` stops and names the two ways to supply it.
- An echo row whose patient is not in `data` is dropped and counted in
  `meta$n_echo_unmatched`.
- A negative echo interval is drawn where it falls, with a warning and a count,
  the rule the function already applies to an operation before the origin.

## 2. hvtiRtemplates: `dc-gfup`

### Study choices

Each is an `EDIT:` line whose comment says why the choice matters.

| choice | meaning |
|---|---|
| `ECHO_DATA` | `NULL`, or the registered echo dataset, read long in its own read so the cohort stays one row per patient |
| `ECHO_KEY` | the columns that identify one echo, ID with `ECHO_TIME` by default; added in review, see #842 |
| `ECHO_WHERE` | rows of the echo dataset to keep, `dplyr::filter()` style, such as transthoracic echoes only |
| `ECHO_TIME` | the echo interval column in years from the operation: in `ECHO_DATA` when it is set, otherwise in the cohort |
| `ECHO_COUNT` | the per-patient echo count column in the cohort, for the per-patient route |
| `ECHO_BY` | `NULL`, or the name of one `EVENTS` entry, which colors the echo figures and drops echoes after its event |
| `POTENTIAL` | `TRUE` draws the percentage-of-potential-follow-up figures |

`ECHO` keeps its meaning: a gray tick per patient on the event panels. Every
new choice defaults to drawing nothing new, but a job written before this
change that already sets `ECHO` does change under hvtiPlotR 2.8.29: the
per-patient route builds the echo table and can warn, and with no
`CLOSE_DATE` the latest echo extends the estimated close date, which moves the
diagonal and the window and potential tables. A job that sets neither `ECHO`
nor any new choice renders unchanged.

### Report

A new "Echo follow-up" section, present when `ECHO_TIME` is set (`ECHO` alone
draws the ticks and no section):

- Patients with any echo, as a count and a percentage of the cohort.
- The last-echo interval: median with 15th and 85th percentiles, in the house
  format.
- Echo frequency by outcome, the report's Table 3a: patients by number of
  echoes, for the whole cohort and for each outcome.
- The echoes dropped after the event, unmatched or after death, each a count.
- The three figures, saved to `graphs/` with the job's other figures and named
  by the same scheme.

## Release order

1. hvtiPlotR, a patch release carrying the new arguments and figures.
2. hvtiRtemplates, whose own bump moves `dc-gfup`'s hvtiPlotR floor to that
   version. `dc-eda` needs no change to keep rendering; drawing the echo figures
   there is a later choice.

Each package's change carries its own `news/` fragment.

## Testing

hvtiPlotR, on synthetic data (`sample_goodness_followup_data()` and a generated
long echo frame):

- Echoes after the event are dropped and counted; an echo on the event day is
  kept.
- The outcome follows the `events` entry's rules, including death on the event
  day and a tie between competing events.
- Long and per-patient routes give the same last echo and count for the same
  patients.
- Percentage of potential follow-up lies between 0 and 100 for valid data,
  with the close-date edge case and a value over 100 warned and counted.
- Each error message, asserted by its text.

hvtiRtemplates:

- Chunk tests on a fixture echo dataset, once for each route.
- Every existing `dc-gfup` gallery job renders unchanged, and a new gallery job
  sets the echo choices.

## Open

- The worklist's rules and the file's name and location, when it is taken up.
- Whether `dc-eda` draws the echo figures by default.
