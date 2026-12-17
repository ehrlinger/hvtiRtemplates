* The `job_status()` and `cancel_job()` examples delete the example file they write. The `run_job()`, `submit_job()`
  and `wait_job()` examples say why check does not run them: each starts or waits on a detached Quarto render that
  would outlive the check. The "Start a new study from a delivered dataset" and "Adopt an existing study" vignettes no
  longer need withr to build.
