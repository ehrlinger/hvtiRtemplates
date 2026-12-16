* `add_job()` now records, on a second comment line under a job's stamp, the commit hvtiRtemplates was installed
  from: `<!-- hvtiRtemplates-install: ehrlinger/hvtiRtemplates@<sha> -->`, or `unknown` for an install from a local
  source or tarball. The stamp line itself is unchanged, so older installs read new jobs as before. When
  `upgrade_job()` finds no base for a chunk because the stamp's template text is not in the archive, as for a job
  scaffolded from a branch or pull-request install, the report's Code carried section names the commit its install line records and gives
  the `git show <sha>:inst/templates/...` that reads the text. A job without the line upgrades as it did.
  A job whose template text has not changed keeps its install line, or its lack of one, so reinstalling the
  package from another commit does not make every job in a study out of date.
