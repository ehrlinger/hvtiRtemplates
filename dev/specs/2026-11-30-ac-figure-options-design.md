# ac figure options and one raster format (2026-11-30)

Behavior changes raised at the 2026-11-30 R template training, agreed with John the same day.
The documentation fixes from that meeting are a separate branch, `docs/study-choices-data-block`.

## Decisions

1. **`X_LABEL`** beside `Y_LABEL`, default `"Years"`. It titles the manuscript figure's x-axis and the
   reading page's (`"<X_LABEL> (log scale)"` on the log panels).
2. **`TIME_SCALE`, display only**, default `1`. Right after the data is read, `d[[TIME]]` is multiplied by it,
   so every printed table, horizon table and figure is in the display unit, and `grid`, `PLOT_MAX`,
   `RISK_TIMES` and `CI_TIMES` are given in that unit. The one exception is `estimates/ac.rds`, `hp`'s
   handoff, which is fitted on the rows as read (`.d_read`) and so stays in TIME's own unit; `hp` and
   later jobs never see a change. Rejected: rescaling the whole job, which would move `hp` too, and
   figures only, which would leave a figure and its table in different units.
3. **TIFF opt-in, for every template.** The three formats are written by this package's
   `.save_figure()` (`R/save-figure.R`), not by hvtiPlotR's `save_manuscript()`. The PNG must stay: the
   report embeds it. The TIFF is now written only under `options(hvtiRtemplates.figure_tiff = TRUE)`, set
   in the job or the study's `.Rprofile`; the ragg notice is given only when one was asked for; an earlier
   TIFF is removed when one was not. Rejected: a study choice in all 37 templates.
4. **`POINTS`**: `"events"` (default, as before), `"ci"` or `"none"`. On the manuscript figure the `"ci"`
   points are drawn from the bars' own data, so each stands on its bar at the estimate it brackets: at the
   event the bar snapped to under straight lines, at the time asked for under `STEPS`, dodged with the bars.
   On the reading page's survival panel `"ci"` marks the last event at or before each `CI_TIMES` time.
   The cumulative-hazard panels keep their points.
5. **`START` and `EXTEND`**, manuscript figure only.
   - `START <- "line"` (default) joins time zero straight to the first event, as SAS does; `"flat"`
     holds the curve level until the first event and drops there. No effect under `STEPS`.
   - `EXTEND <- TRUE` ends each stratum's curve at its last event and adds a layer carrying that estimate
     on to `plot_max`. The tail keeps the stratum's color and line type, thinner and at 40% opacity: a
     fixed dashed tail would be indistinguishable from stratum 2, which is already dashed.
   - Both change the drawing only. No data, table or saved estimate moves, because a job's output feeds
     downstream jobs.

## Tests

`test-ac-template.R` drives the chunks as the existing tests do: the axis titles; rescaled tables beside
an unscaled `ac.rds`; points under each `POINTS` value, under straight lines and steps, overall and
stratified; the first segment under each `START`; the tail's ends, opacity and line types under `EXTEND`,
and its flipped copy under `COMPLEMENT = "both"`. `test-save-figure.R` covers the default with no TIFF and
no ragg query; the template tests now expect a PNG and a PDF.
