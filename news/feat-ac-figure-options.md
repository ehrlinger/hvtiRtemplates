- **Figures are saved as a PNG and a PDF, and no longer as a TIFF unless asked for.** Every template saved
  three files per figure, and the second raster copy doubled what a figures folder synced to SharePoint
  carried. The PNG goes into Word and the report, the PDF to the illustrator and the publisher. A journal that
  wants a TIFF gets one under `options(hvtiRtemplates.figure_tiff = TRUE)`, set in the job or in the study's
  `.Rprofile`. **Re-rendering a job without it deletes the TIFF an earlier render left**, so no stale copy
  sits beside the new figures: copy a TIFF already sent to a journal elsewhere first, or set the option.
  Raised at the 2026-11-30 template training.
- `ac` gains five study choices from the same training, each changing only what the report shows:
  - `X_LABEL`, the figures' x-axis title, beside `Y_LABEL`. It was hard-coded "Years".
  - `TIME_SCALE`, which shows time in another unit: `12` shows a TIME in years as months, `365.2425` as
    days. Every table and figure is then in that unit, and so are `grid`, `PLOT_MAX`, `RISK_TIMES` and
    `CI_TIMES`. The life table saved for `hp` stays in TIME's own unit.
  - `POINTS`: `"events"` (as before) puts a point at each event, `"ci"` only at each `CI_TIMES` bar, for a
    lighter figure when events are many, and `"none"` draws none.
  - `START <- "flat"` holds the straight-line curve at 100% until the first event, rather than joining time
    zero straight to it.
  - `EXTEND <- TRUE` ends the solid curve at the last event and carries its estimate on, thinner and
    faded, to `PLOT_MAX` or the end of follow-up. No time or estimate in the data moves.
