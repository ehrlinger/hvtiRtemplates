* `hz_theta()` is exported. It builds a multiphase fit's `theta0` from starting values named as a SAS `PARMS`
  statement names them (`MUE`, `THALF`, `MUL`, ...), on the natural scale, so no position is counted and no `log()`
  is written by hand. The `hz` template's study choices and the restart line its report prints now call
  `hvtiRtemplates::hz_theta()`. Jobs that call `hvtiRtemplates:::.hz_theta()` keep working: it is the same function.
