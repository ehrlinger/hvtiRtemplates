# Design: the `br` converter for `migrate_job()`

2026-12-02. In the converter series (`dev/specs/2026-11-30-hazard-chain-converters-plan.md`), after `bh`.

## What a `br` SAS job is

A `br` job is a `bl` job with `PROC=REG`: the library's `%BOOTREG` screens a linear model's candidates by
bootstrap stepwise selection. The R side is the same pair: the `br` report and a runner that screens with
`hvtiRbootstrap::boot_select()` and `fit_linear()` where `bl`'s uses `fit_logistic()`. The two runners differ
in nothing a migration fills.

## The converter is bl's, given the prefix

`.migrate_br()` calls `.migrate_bl()` with `prefix = "br"`, which names the regions (`br-model`, `br-data`,
`br-screen`, `br-expect`) and the `PROC=` the call must name. Everything in
`2026-12-02-bl-converter-design.md` holds, with two differences:

- **`PROC=REG` is required.** `PROC=` defaults to `LOGISTIC`, so a call that omits it is a `bl` screen, and is
  refused here with a reason naming `bl`. `bl` refuses `PROC=REG` the same way, naming `br`.
- **`ORDER=` is not read.** The macro passes `ORDER=` to PROC LOGISTIC alone and blanks it for every other
  PROC, so `ORDER=ASCENDING` changes nothing in a `br` job and is not refused.
- **The outcome must be a number.** `lm()` fits a factor or text response without an error and returns
  coefficients that mean nothing, so when the registered dataset holds the outcome as anything but a number the
  model keeps its markers and the report says why. `bl`'s `glm()` reads a factor, so `bl` is not held to it.

## Status

Built 2026-12-02. `bc` (`PROC=PHREG`) is not folded in: its model statement is `time*status(0) = ...`,
which `bl`'s model reader refuses, and its runner fits a Cox model.
