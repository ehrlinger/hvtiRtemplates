* `submit_job()` and `run_job()` now run a runner (`<prefix>.<subject>.<type>.runner.R`, for `bh`, `bl`, `br`, `bc`
  and `hm`) in the background, and `job_status()` and `cancel_job()` follow and stop it. The runner runs as a child
  `Rscript` of the R that submitted it, from the study root, so the study's `.Rprofile` applies and the terminal
  command with its full R path and `env -u R_HOME` is no longer needed. Its run files are
  `<stem>@runner.run.yml` and `<stem>@runner.run.log`, apart from its report's. `run_job()` checks only the R version,
  the study's packages, that the runner is not already running and that its report is not rendering, then submits
  without waiting. `final`, `params`
  and `output_file` are refused for a runner, as being for a report.
* While a runner is submitted or running, its own report is refused by `render_job()`, `submit_job()` and `run_job()`,
  which name the runner and how to follow or stop it: the report reads what the runner saves. A runner is refused
  in turn while its report, or an `output_file` render of it, is submitted or running, and the two submits share the
  runner's claim, so a runner and its report started at once cannot both start. Other reports in the
  study render as usual, because a runner takes no Quarto lock.
* `render_job()` still refuses a runner, and now points to `submit_job()` first. The runner headers, the templates
  README and "Running a job that takes hours" lead with `submit_job()` and keep the terminal command as the fallback.
