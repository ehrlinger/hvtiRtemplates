# upgrade_job()'s one split: a vt-fit job from before eligibility moved to its own
# job (vt-eligibility, 2026-12-02). Such a job holds its eligibility choices
# (ELIGIBILITY and the rest) and no ELIG_SET. Upgraded, they go to a
# vt-eligibility job beside it, whose set the upgraded vt-survival_fit job reads by ELIG_SET.
# A job with TIME <- NULL judged eligibility alone, so it becomes the
# vt-eligibility job and no vt-survival_fit job is written. Design:
# dev/specs/2026-12-02-vt-eligibility-design.md, decision A.

# The choices vt-fit carried before the split that the eligibility job now owns.
.vt_eligibility_choices <- c("ELIGIBILITY", "COMBINE", "GOWER_REFERENCE", "SID_SET", "ISOLATION_CUTOFF", "AGE_CAP",
                             "ELIGIBILITY_VARS", "ORDINAL")

# NULL unless `old` is a vt-fit job from before the split; otherwise list(eligibility_only).
# `row` is the template the job upgrades to: vt-survival_fit, the name vt-fit took on 2026-12-03.
.vt_split_needed <- function(row, old) {
  if (!identical(row$prefix[[1L]], "vt") || !identical(row$qualifier[[1L]], "survival_fit")) return(NULL)
  ch <- .job_choices(old)
  if (!"ELIGIBILITY" %in% ch$name || "ELIG_SET" %in% ch$name) return(NULL)
  list(eligibility_only = .vt_choice_is_null(old, ch, "TIME"))
}

# Whether a choice is assigned NULL, read from its source text without running it.
.vt_choice_is_null <- function(lines, ch, name) {
  at <- ch[ch$name == name & !ch$duplicated, , drop = FALSE]
  if (!nrow(at)) return(FALSE)
  e <- parse(text = paste(.choice_parts(lines, at[1L, ])$own, collapse = "\n"))[[1L]]
  is.null(e[[3L]])
}

# `lines` with the named choices removed, each with the comment block directly above it.
.vt_drop_choices <- function(lines, names) {
  ch <- .job_choices(lines)
  ch <- ch[ch$name %in% names, , drop = FALSE]
  for (i in rev(seq_len(nrow(ch)))) {
    parts <- .choice_parts(lines, ch[i, ])
    rest <- paste0(parts$before, parts$after)
    # Another statement on the same line stays; a trailing comment goes with its choice.
    keep <- if (nzchar(trimws(sub("#.*$", "", rest)))) sub("\\s*#.*$", "", rest) else character()
    lines <- c(lines[seq_len(ch$block_start[[i]] - 1L)], keep, lines[-seq_len(ch$end[[i]])])
  }
  lines
}

# `lines` with `text` inserted at the end of the `edit-study-choices` chunk.
.vt_append_choice <- function(lines, text) {
  chunks <- .qmd_chunks(lines)
  at <- chunks$close[which(chunks$label == "edit-study-choices")[1L]]
  append(lines, text, after = at - 1L)
}

# A note that marks a choice upgrade_job() wrote, so the job renders as a draft until checked.
.vt_split_note <- function(what) {
  paste("#", .edit_token(), "upgrade_job() set this when it split eligibility out of vt-fit;", what)
}

# The old vt-fit job rewritten as the choices of a vt-eligibility job: the
# eligibility choices and the shared ones (data, arms, imputation, seed), the
# forests' predictors (or screen) as the variables judged on when the job named
# no ELIGIBILITY_VARS, and NTREE as PS_NTREE, so the propensity comparison and
# with it every flag is the one vt-fit gave. Choices only vt-fit has are dropped
# here rather than reported as not placed: they stay in the vt-fit job.
.vt_split_eligibility_old <- function(old, keep) {
  ch <- .job_choices(old)
  own <- function(name) {
    at <- ch[ch$name == name & !ch$duplicated, , drop = FALSE]
    if (nrow(at)) .choice_parts(old, at[1L, ])$own
  }
  vars_null <- !"ELIGIBILITY_VARS" %in% ch$name || .vt_choice_is_null(old, ch, "ELIGIBILITY_VARS")
  added <- character()
  if (vars_null && !.vt_choice_is_null(old, ch, "VP_SET") && "VP_SET" %in% ch$name) {
    # The screen in VP_SET chose the variables: the eligibility job reads it too.
    added <- c(.vt_split_note("NULL judges on the screen in VP_SET, as vt-fit did; check it."),
               "ELIGIBILITY_VARS <- NULL")
  } else if (vars_null && "PREDICTORS" %in% ch$name) {
    p <- own("PREDICTORS")
    p[[1L]] <- sub("^PREDICTORS\\s*(<-|=)\\s*", "ELIGIBILITY_VARS <- ", p[[1L]])
    added <- c(.vt_split_note("these were vt-fit's PREDICTORS, which eligibility was judged on; check them."), p)
  }
  if ("NTREE" %in% ch$name) {
    n <- own("NTREE")
    n[[1L]] <- sub("^NTREE\\s*(<-|=)\\s*", "PS_NTREE <- ", n[[1L]])
    added <- c(added, n)
  }
  drop <- setdiff(ch$name, setdiff(keep, c(if (length(added) && vars_null) "ELIGIBILITY_VARS", "PS_NTREE")))
  out <- .vt_drop_choices(old, drop)
  if (length(added)) out <- .vt_append_choice(out, added)
  out
}

# The old vt-fit job without the choices the eligibility job took, reading that
# job's set by ELIG_SET under a marker.
.vt_split_fit_old <- function(old, set) {
  out <- .vt_drop_choices(old, .vt_eligibility_choices)
  .vt_append_choice(out, c(.vt_split_note("the vt-eligibility job beside it saves this set; check it."),
                           paste0("ELIG_SET <- \"", set, "\"")))
}

# The report's account of the split. Old-line numbers above it count the old
# job as split, the choices the other job took left out; the old job itself is
# archived whole.
.vt_split_report <- function(split, elig, elig_old, path, backup, root) {
  lst <- function(x) if (length(x)) paste0("- ", x) else "None."
  head <- c("## Split", "",
            "This vt-fit job is from before eligibility had a job of its own, vt-eligibility (2026-12-02). Its ",
            "eligibility choices went to that job; the old-line numbers above count the old job without the ",
            "choices the other job took. The old job is archived whole.", "")
  if (split$eligibility_only) {
    return(c(head, "It judged eligibility alone (`TIME <- NULL`), so it became the vt-eligibility job above, and no ",
             "vt-survival_fit job was written.", ""))
  }
  rel <- function(p) {
    p <- .canonical_path(p)
    if (startsWith(p, paste0(root, "/"))) substring(p, nchar(root) + 2L) else p
  }
  u <- elig$upgraded
  c(head, paste0("The eligibility job: ", rel(elig$target), ". Render it before this one: `ELIG_SET`, under a ",
                 "marker, names its set."), "",
    "### Carried to the eligibility job", "", lst(paste0("`", u$carried, "`", recycle0 = TRUE)), "",
    "### New in the eligibility job", "", "Left at the template's default.", "",
    lst(paste0("`", u$new, "`", recycle0 = TRUE)), "",
    "### Markers left in the eligibility job", "",
    lst(paste0("line ", grep(.edit_token(), u$lines, fixed = TRUE), recycle0 = TRUE)), "")
}

.vt_split_message <- function(split, elig) {
  if (split$eligibility_only) {
    return(" It judged eligibility alone, so it is now a vt-eligibility job; no vt-survival_fit job was written.")
  }
  paste0(" Its eligibility choices are in ", basename(elig$target), ", which saves the set ELIG_SET names: ",
         "render it first.")
}
