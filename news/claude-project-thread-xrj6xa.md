* `upgrade_job()` carries an `hz` job's model. `phases` and `theta0`, the phases and starting values a study writes
  under their `EDIT:` markers, are lower case, so an upgrade took them for template code and put the template's
  defaults back, even when the template had not moved. A lower-case assignment in `edit-study-choices` is now a
  choice when the current template has it too, which also carries `ac`'s `grid` and `labs` and `hp`'s `years` and
  `t_max`.
* `upgrade_job()` carries a study's code edits in `edit-*` and `optional-*` chunks, such as `hz`'s Shape B in
  `edit-start` or an alternative model in `optional-alt-model-choices`, which used to come from the current template.
  Each such chunk is merged from the template the job was copied from, the job and the current template: a line only
  the study changed is kept, and a line only the template changed takes the template's text. Where both changed, the
  study's code is kept and the template's is written below it, commented out under an `EDIT:` marker. A job whose
  template cannot be found keeps its code in a chunk whose code differs, with the template's chunk commented out
  under a marker, as does a chunk where a choice shares a line with study code, which cannot be merged. The
  report's new Code carried section names each chunk.
