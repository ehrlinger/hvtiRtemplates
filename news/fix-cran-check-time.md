* `template_list()` keeps the list it builds until a template or the catalog file is added, removed or changed, as their
  content hashes show. It read every template on each call, and `migrate_job()` builds it three times, so a migration
  read about 170 files where it now reads about 30.
* In the 30 slowest test files, only the cheap tests run in a CRAN-mode check, among them one end-to-end run of each SAS
  converter; the rest run only with `NOT_CRAN=true` (CI, `devtools::test()`). `R CMD check --as-cran` in CRAN mode so
  keeps within CRAN's 10-minute budget. The full suite is unchanged.
