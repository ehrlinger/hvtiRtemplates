- `upgrade_job()` leaves a job or runner whose template text is unchanged as it is when only the version in its stamp
  differs, as for every unchanged template once a release bumps the version. It rewrote every such job and wrote an
  `_archive` pair for each.
