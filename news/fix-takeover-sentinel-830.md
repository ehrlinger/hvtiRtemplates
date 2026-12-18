- A render no longer leaves the study's render lock behind when an earlier render left an empty
  `provenance-render.lock.takeover` directory beside it, so the next `run_job()` is not refused on the study's render
  lock (#830). On a network share, removing that directory could leave it empty, its last file still held open, and
  every later release then skipped the lock without a word. The directory is now renamed aside before it is removed,
  as the lock is, and a release that finds one over a minute old and empty clears it. One that still holds a render's
  claim is never cleared by age: the release leaves the lock and warns, naming both directories to delete once no
  render is running in the study.
