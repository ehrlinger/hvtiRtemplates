* `template_list()` keeps the list it builds until a template or the catalog file is added, removed or rewritten.
  It read every template on each call, and `migrate_job()` builds it three times, so a migration read about 170
  files where it now reads about 30.
