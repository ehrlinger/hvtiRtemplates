* `upgrade_job()` carries an `hz` job's model. `phases` and `theta0`, the phases and starting values a study writes
  under their `EDIT:` markers, are lower case, so an upgrade took them for template code and put the template's
  defaults back, even when the template had not moved. A lower-case assignment in `edit-study-choices` is now a
  choice when the current template has it too, which also carries `ac`'s `grid` and `labs` and `hp`'s `years` and
  `t_max`. Code elsewhere in an `edit-*` chunk, such as `hz`'s Shape B in `edit-start` or `edit-response`, still
  comes from the current template and is named in the report.
