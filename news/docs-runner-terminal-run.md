* Every runner (`bh`, `bl`, `br`, `bc` and `hm`) now says, in its header, to start it from a terminal on the
  server with `nohup` and `Rscript` from the study root, not with `source()` in an RStudio console. A runner
  takes hours, and a sourced run ends with the RStudio or Posit Workbench session at a time limit or a dropped
  connection, and that run saves nothing. The templates README ("Run a runner from a terminal on the server")
  gives the command and why each part of it matters, and the hazard pipeline article points to it for `hm`.
* "Running a job that takes hours" opens with a table of which to use when: the Render button or `render_job()`
  for a short report, `run_job()` for a long one, `submit_job()` for the detached render without the checks, and
  the terminal command for a runner, which `run_job()` and `submit_job()` are not built for.
  Each row says how to follow and stop that kind of job: `job_status()` and `cancel_job()` for a report, and for a
  runner, which they do not see, `tail -f` on its log, `ps -p` and `kill`.
