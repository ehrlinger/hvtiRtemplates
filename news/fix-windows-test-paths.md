- When `render_job()` already retried and a file in the job's `_files` folder is still held, the `lsof` and
  `rm -rf` commands it suggests quote the folder for `sh` on every platform. On Windows they were quoted with
  double quotes, which `sh` would still expand `$` and backticks inside.
