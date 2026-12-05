* `render_job()`, `submit_job()` and `run_job()` refuse a file that is not a report's `.qmd`. They checked only that
  the file existed, and Quarto renders a `.R` script, so a runner given to one of them ran its hours-long screen as
  an untested render. A `*.runner.R` is now refused with the terminal command that starts it, naming it by its
  absolute path, quoted for the shell, so the command works from the study root and from a folder whose name has a
  space; any other file is refused as not a report.
  The templates README and "Running a job that takes hours" say so, where they said these functions did not
  refuse a runner.
