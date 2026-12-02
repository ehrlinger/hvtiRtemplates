* `migrate_job()`'s `hs-setup` and `ac` converters now trust only the server
  library's own `%USMATCHD` and `%KAPLAN`, as `lg` already did. A job that
  `%INCLUDE`s any other code before the call, defines the macro itself, points
  the library's fileref elsewhere or sets `SASAUTOS=`, `MSTORED` or
  `SASMSTORE=` is left for review: the choices keep the template's values and
  their `EDIT:` markers. Before, `hs-setup` trusted an include naming `usmatchd`
  in any directory, and `ac` read the calls with the library's defaults whatever
  the job included. `ac` now lists the library's own include lines as ignored
  rather than unresolved.
