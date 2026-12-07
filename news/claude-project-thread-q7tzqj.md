* The test that a rendering report blocks its runner now skips on Windows, as the file's other tests that submit a
  runner do: its last step submits the runner, and `submit_job()` cannot run one there.
