- `run_job()` names `wait_job()` beside `job_status()` in the line it ends on, and its help shows how to run two jobs
  one after the other. `wait_job()` takes the job's path, not the status `run_job()` returns; given that status, it now
  says so instead of reporting that `path` is not an existing job file.
- `run_job(queue = TRUE)` waits for another job's render to end when the study's render lock is the only check that
  fails, then checks again and submits, so the next of several jobs can be started before the one rendering ends. Any
  other failure is still refused at once, as is a block that will not end by itself, such as a claim a crashed render
  left behind. Of several jobs queued in a study, only the first submits when the render ends, and the rest wait in
  turn. Two `run_job()` calls on reports whose checks pass together no longer both submit: the second waits with
  `queue = TRUE` and is otherwise refused. A claim whose `run_job()` stopped while submitting is named for deletion;
  one from another node is only judged left behind by its age, so check that node first. A runner takes no claim. A
  refusal by `run_job()`'s own checks is an error of class `hvtiRtemplates_run_refused`; two calls on the same job
  can both pass them, and the second is then refused by `submit_job()` as already running.
- The line `run_job()` ends on names the job in full in its `job_status()` and `wait_job()` calls, unless the session
  is in the study root, so the call can be pasted into the session that ran it. The calls suggested beside a failed
  check still name the job from the study root.
