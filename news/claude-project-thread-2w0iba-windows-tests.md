* Four tests of the follow-up calls `job_status()` and `run_job()` print, added in 1.7.4's run, now pass on Windows: they
  expect the path as the escaped R string literal the hint prints, compare a printed report path as a file, and use a
  job name Windows allows.
