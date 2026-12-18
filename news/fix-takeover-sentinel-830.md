- A render no longer leaves an empty `provenance-render.lock.takeover` directory beside the study's render lock, which
  made every later render leave the lock behind, so that the next `run_job()` was refused on the study's render lock
  (#830). On a network share, removing that directory in place could leave it empty, its last file still held open.
  It is now renamed aside before it is removed, as the lock is. A release that finds such a directory it did not make
  still leaves the lock, since a render taking it over may be paused there, but no longer silently: once the directory
  is over a minute old, it warns, naming both directories to delete once no render is running in the study. Delete
  any such directory an earlier version left.
