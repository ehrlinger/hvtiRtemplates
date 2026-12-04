* `render_job()`, `submit_job()` and `run_job()` refuse a file that is not a report's `.qmd`. They checked only that
  the file existed, and Quarto renders a `.R` script, so a runner given to one of them ran its hours-long screen as
  an untested render. A `*.runner.R` is now refused with the terminal command that starts it, naming it by its
  absolute path so the command works from the study root; any other file is refused as not a report.
