- `run_job()` names `wait_job()` beside `job_status()` in the line it ends on, and its help shows how to run two jobs
  one after the other. `wait_job()` takes the job's path, not the status `run_job()` returns; given that status, it now
  says so instead of reporting that `path` is not an existing job file.
