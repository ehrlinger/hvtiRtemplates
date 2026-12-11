* A render that stops on an error in a chunk, such as a `guard_long_fit()` refusal, no longer ends in
  `Internal error in cli::ansi_strwrap()`. That error is cli failing to format Quarto's report when it holds colored
  text beside a knitr progress bar, and it took the job's own error with it. `render_job()` now says the job stopped
  with an error and that Quarto printed it above, or in the run log for a background run, where a failed chunk is
  named on the `Quitting from` line.
