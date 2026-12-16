* `dc-gfup` reports echo follow-up. Seven study choices: `ECHO_DATA` reads a registered echo dataset, one row per
  echo, in its own read so the cohort stays one row per patient; `ECHO_WHERE` filters it; `ECHO_TIME` names the
  echo interval; `ECHO_KEY` names the columns that identify one echo, ID with `ECHO_TIME` by default, and echo rows
  with a missing interval are left out before the read; `ECHO_COUNT` gives a per-patient count when there is no
  echo dataset; `ECHO_BY` names an `EVENTS` entry whose outcome colors the echo figures and whose event ends echo
  follow-up; `POTENTIAL` draws each patient's percentage of potential follow-up. That percentage counts living
  patients: alive with no event for an event panel and for echo under `ECHO_BY`, and alive at last follow-up
  otherwise. A new "Echo follow-up" section gives the patients with an echo, the last echo's median and 15th and
  85th percentiles, patients by number of echoes overall and by outcome, and the echo triangle, echo count and
  potential follow-up figures. A job that sets none of them gains no echo section.
  A job that already sets `ECHO` changes under hvtiPlotR 2.8.29,
  which this template now needs: the per-patient route builds the echo table (and can warn of echoes after death or
  negative intervals), and with no `CLOSE_DATE` the latest echo extends the estimated close date, which moves the diagonal
  and the window and potential tables. `POTENTIAL` draws the per-panel percentage of potential follow-up with or without
  echo input, under its own heading.

* `dc-gfup`'s "Before this goes in a manuscript" notice now checks the echo section and the potential follow-up figures
  too: the echo summary's counts, the patients behind the last echo's median and percentiles, each cell of the
  patients-by-echoes table overall and by outcome, the `ECHO_BY` outcomes the echo figures color by, and each echo or
  potential figure drawn from fewer than 5 patients. With no `CLOSE_DATE`, an outlying echo interval is flagged beside
  the follow-up one, and the window table says the latest echo can set the close date. A patient with an echo and no
  `ECHO_COUNT` value is counted in a note under the patients-by-echoes table. Nothing is suppressed; the notice flags.
  The echo summary gains a row for echoes with a negative interval, and the window table one for follow-up past the
  close date, two counts hvtiPlotR only warned of; both reach the notice, as does the potential follow-up table's
  own `past_close` column. A quantile row or figure drawn from few patients gets its own sentence there, not a table
  cell's, and so does a count that is not of patients (echoes, patient-panels).

* `dc-gfup`'s echo read is stricter and says more. From `ECHO_DATA`, an infinite echo interval is dropped with the
  missing ones and counted with them; from a cohort column (no `ECHO_DATA`), it is set missing, so that patient
  draws no echo, and the echo summary counts it. Either way it no longer makes the estimated close date infinite. A same-day duplicate echo stops naming `ECHO_KEY`, the choice to edit, not `KEY`. Echoes left
  outside the cohort because the ID is text in one dataset and a number in the other say so, when one of them would
  have matched as text. With no echo counted,
  the summary prints a sentence in place of a quantile row of `NA`. On the per-patient route a cohort with two rows
  for one ID stops. The panel headings say "echoes marked" when an echo dataset gives several to a patient. The
  "Echoes matching no patient" row is gone: echoes outside the cohort are left out first, so it was always 0.

* The floor on hvtiPlotR rises to 2.8.29, so every template that checks hvtiPlotR now asks for 2.8.29 and stops before
  rendering on an older one: `ac`, `cm-cox`, `dc-eda`, `dc-stddiff`, `dc-tables`, `dc-trends`, `hp`, `hs-concordance`,
  `lg`, `lp-mirror`, `rfs-explain`, `rfs-fit`, `rhf-explain`, `rhf-fit`, `sid-clusters`, `sid-stability`,
  `vt-eligibility`, `vt-survival_explain` and `vt-survival_fit`. Only `dc-gfup` uses what 2.8.29 adds; the others
  move because a template never checks for less than the package's own floor.
