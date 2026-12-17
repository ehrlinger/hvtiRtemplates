- `run_job()` names `wait_job()` beside `job_status()` in the line it ends on, and its help shows how to run two jobs
  one after the other. `wait_job()` takes the job's path, not the status `run_job()` returns; given that status, it now
  says so instead of reporting that `path` is not an existing job file.
- `run_job(queue = TRUE)` waits for another job's render to end when the study's render lock is the only check that
  fails, then checks again and submits, so the next of several jobs can be started before the one rendering ends. Any
  other failure is still refused at once. A refusal is an error of class `hvtiRtemplates_run_refused`.
