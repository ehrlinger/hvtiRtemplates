# Carrying a study's code edits through upgrade_job(): each `edit-*` and
# `optional-*` chunk is merged by .merge3() from three texts, the template the
# job was copied from (the base), the job and the current template. A line only
# the study changed is kept; a line only the template changed takes the
# template's text; where both changed, the study's is kept and the template's
# is written below it, commented out under a marker, so the job renders as a
# draft until someone decides. Asked 2026-12-10, finishing the merge of
# dev/specs/2026-10-22-upgrade-job-merge-design.md with that rule in place of
# conflict markers.
#
# Choices are carried by name in .upgrade_lines(), so each is masked to one
# line here first: a study's value is not an edit for the merge to weigh.

.merge_mark <- "\001hvti-choice "

# The template texts a job may have been copied from: `exact`, read from its
# stamp, empty when the stamp or the archive is missing; and `known`, every
# text the archive and the installed template hold for `template`, under any
# name it had. A chunk whose code matches a known text's was not edited.
.job_bases <- function(old, template) {
  stamp <- .read_stamp(old)
  exact <- if (is.null(stamp)) list() else
    tryCatch(lapply(.base_candidates(stamp$template, stamp$version, stamp$sha256), `[[`, "lines"),
             error = function(e) list())
  known <- tryCatch({
    history <- .template_history()
    renames <- .template_renames()
    names <- c(template, if (!is.null(stamp)) stamp$template,
               sub("-", ".", renames$from[sub("-", ".", renames$to, fixed = TRUE) == template], fixed = TRUE))
    shas <- unique(history$index$sha256[history$index$template %in% names])
    lapply(shas, function(sha) .text_lines(history$texts[[sha]]))
  }, error = function(e) list())
  current <- tryCatch(.current_template(template), error = function(e) NULL)
  if (!is.null(current)) known <- c(known, list(.text_lines(current$text)))
  list(exact = exact, known = known)
}

# A chunk's body lines, or NULL when `lines` has no chunk of that label.
.chunk_body <- function(lines, chunks, label) {
  k <- which(chunks$label == label)[1L]
  if (is.na(k)) return(NULL)
  if (chunks$close[[k]] > chunks$open[[k]] + 1L) lines[(chunks$open[[k]] + 1L):(chunks$close[[k]] - 1L)] else character()
}

# A chunk body with each choice `keep()` accepts as one mark line, and the
# choices' own lines by name. NULL when a choice shares a line with other code,
# is assigned twice, or the chunk does not parse: such a chunk is not merged.
.mask_chunk <- function(body, keep, any_case) {
  ch <- tryCatch(.job_choices(c("```{r}", body, "```"), any_case), error = function(e) NULL)
  if (is.null(ch)) return(NULL)
  ch <- ch[keep(ch$name), , drop = FALSE]
  if (any(ch$duplicated)) return(NULL)
  text <- list()
  for (i in rev(seq_len(nrow(ch)))) {
    s <- ch$start[[i]] - 1L
    e <- ch$end[[i]] - 1L
    shares <- nzchar(trimws(.bytes(body[[s]], 1L, ch$first_byte[[i]] - 1L))) ||
      !grepl("^\\s*(#.*)?$", .bytes(body[[e]], ch$last_byte[[i]] + 1L))
    if (shares) return(NULL)
    text[[ch$name[[i]]]] <- body[s:e]
    body <- c(body[seq_len(s - 1L)], paste0(.merge_mark, ch$name[[i]]), body[-seq_len(e)])
  }
  list(lines = body, text = text)
}

# A chunk body's code with its choices taken out, as .residual_code() reads
# it, or NULL when the chunk does not parse.
.chunk_residual <- function(body, keep, any_case) {
  if (is.null(body)) return(NULL)
  lines <- c("```{r}", body, "```")
  ch <- tryCatch(.job_choices(lines, any_case), error = function(e) NULL)
  if (is.null(ch)) return(NULL)
  .residual_code(lines, .qmd_chunks(lines)[1L, ], ch[keep(ch$name), , drop = FALSE])
}

# Mark lines back to the choices' lines in `text`; a mark `text` lacks is dropped.
.unmask_chunk <- function(lines, text) {
  out <- lapply(lines, function(l) {
    if (startsWith(l, .merge_mark)) text[[substring(l, nchar(.merge_mark) + 1L)]] else l
  })
  as.character(unlist(out))
}

# The template's version of a region, commented out under a marker.
.template_block <- function(why, lines) {
  lines <- lines[!grepl("^#\\|", lines)]
  c(paste("#", .edit_token(), why), if (length(lines)) paste0("# ", lines), "# (end of the template's version)")
}

.why_both <- paste("upgrade_job(): you and the template both changed the code above. The template's current",
                   "version is below, commented out: keep yours, take it or combine them, then delete this block.")
.why_removed <- paste("upgrade_job(): you changed the code above and the current template no longer has it:",
                      "keep it or delete it, then delete this line.")
.why_unmasked <- paste("upgrade_job(): a choice in this chunk shares a line with other code, so it could not be merged",
                       "and keeps your code. The template's current chunk is below, commented out: compare them, then",
                       "delete this block.")
.why_no_base <- paste("upgrade_job(): the template this job was copied from is not known, so this chunk keeps your",
                      "code. The template's current chunk is below, commented out: compare them, then delete this block.")

# .merge3()'s conflict regions resolved by the rule above. A region where both
# sides hold only comments takes the study's, plus any template comment line
# new since the base, unless the study had deleted a marker there.
.resolve_conflicts <- function(m, text, have = character()) {
  lines <- m$lines
  n <- 0L
  is_comment <- function(x) all(grepl("^\\s*(#.*)?$", x) & !grepl("^#\\|", x))
  token <- .edit_token()
  for (k in rev(seq_len(nrow(m$conflicts)))) {
    r <- lines[m$conflicts$start[[k]]:m$conflicts$end[[k]]]
    at_base <- which(startsWith(r, "|||||||"))[1L]
    at_tmpl <- which(r == "=======")[1L]
    j <- r[seq_len(at_base - 2L) + 1L]
    b <- r[seq_len(at_tmpl - at_base - 1L) + at_base]
    t <- r[seq_len(length(r) - at_tmpl - 1L) + at_tmpl]
    rest <- function(x, at_end) (if (at_end) utils::tail else utils::head)(x, length(x) - length(b))
    # One side only added whole choices, comments or blank lines before or after
    # the base's: both changes fit. Code added beside a changed line is a
    # conflict, as in diff3: `f(` made `h(` with an argument edited inside it
    # would otherwise move the study's argument into another call.
    added <- function(x, at_end) {
      length(x) >= length(b) && identical(if (at_end) utils::head(x, length(b)) else utils::tail(x, length(b)), b) &&
        all(startsWith(rest(x, at_end), .merge_mark) | grepl("^\\s*(#.*)?$", rest(x, at_end)))
    }
    resolved <- if (is_comment(j) && is_comment(t)) {
      resolved_marker <- any(grepl(token, b, fixed = TRUE)) && !any(grepl(token, j, fixed = TRUE))
      if (resolved_marker) j else c(j, setdiff(t, c(b, j)))
    } else if (added(t, TRUE)) {
      c(j, rest(t, TRUE))
    } else if (added(t, FALSE)) {
      c(rest(t, FALSE), j)
    } else if (added(j, TRUE)) {
      c(t, rest(j, TRUE))
    } else if (added(j, FALSE)) {
      c(rest(j, FALSE), t)
    } else {
      n <- n + 1L
      # A choice the template added in this region is written live below the
      # study's lines, as no_base() writes one, or it would exist only as a
      # comment and the job would fail on it.
      marks <- function(x) x[startsWith(x, .merge_mark)]
      extra <- setdiff(marks(t), c(marks(j), marks(b), paste0(.merge_mark, have)))
      c(j, extra, if (length(t)) .template_block(.why_both, .unmask_chunk(t, text)) else paste("#", token, .why_removed))
    }
    lines <- c(lines[seq_len(m$conflicts$start[[k]] - 1L)], resolved, lines[-seq_len(m$conflicts$end[[k]])])
  }
  list(lines = lines, conflicts = n)
}

# The staged template `new` with the study's code edits merged into its
# `edit-*` and `optional-*` chunks. `bases` is .job_bases()'s: a chunk whose
# exact candidates disagree has no base, and then keeps the study's code only
# when it matches none of the known texts.
# Returns list(lines, regions): one row per chunk where the job's code was
# carried or not merged, with its status and the number of marked conflicts.
.merge_job <- function(old, new, bases = list(exact = list(), known = list())) {
  any_case <- "edit-study-choices"
  oc <- .qmd_chunks(old)
  nc <- .qmd_chunks(new)
  labels <- nc$label[!is.na(nc$label) & grepl("^(edit|optional)-", nc$label)]
  labels <- unique(labels[labels %in% oc$label])
  lower <- tryCatch(intersect(.job_choices(old, any_case)$name, .job_choices(new, any_case)$name),
                    error = function(e) character())
  keep <- function(n) grepl("^[A-Z][A-Z0-9_]*$", n) | n %in% lower
  code <- function(x) x[!grepl("^\\s*(#.*)?$", x)]
  regions <- data.frame(chunk = character(), status = character(), conflicts = integer())
  # Bottom up, so each replacement leaves the earlier chunks' lines valid.
  for (lab in rev(labels)) {
    k <- which(nc$label == lab)[1L]
    m_job <- .mask_chunk(.chunk_body(old, oc, lab), keep, any_case)
    m_tmpl <- .mask_chunk(.chunk_body(new, nc, lab), keep, any_case)
    if (identical(.chunk_body(old, oc, lab), .chunk_body(new, nc, lab))) next
    if (is.null(m_job) || is.null(m_tmpl)) {
      # A choice shares a line with other code, so the chunk cannot be merged.
      # Code the study added there would be lost unseen, so unless the code
      # around the choices is a template's own, the study's chunk is kept, with
      # the template's commented out below it under a marker (review of #793).
      job_body <- .chunk_body(old, oc, lab)
      resid <- .chunk_residual(job_body, keep, any_case)
      known <- lapply(c(list(new), bases$known), function(b) .chunk_residual(.chunk_body(b, .qmd_chunks(b), lab), keep, any_case))
      if (!is.null(resid) && any(vapply(known, identical, logical(1L), resid))) next
      tmpl_body <- .chunk_body(new, nc, lab)
      have <- tryCatch(.job_choices(c("```{r}", job_body, "```"), any_case)$name, error = function(e) character())
      tc <- tryCatch(.job_choices(c("```{r}", tmpl_body, "```"), any_case), error = function(e) NULL)
      extra <- if (is.null(tc)) character() else
        unlist(lapply(which(keep(tc$name) & !tc$name %in% have), function(i) tmpl_body[(tc$start[[i]]:tc$end[[i]]) - 1L]))
      lines <- c(job_body, extra, .template_block(.why_unmasked, tmpl_body))
      new <- c(new[seq_len(nc$open[[k]])], lines, new[-seq_len(nc$close[[k]] - 1L)])
      regions <- rbind(data.frame(chunk = lab, status = "not merged", conflicts = 1L), regions)
      next
    }
    if (identical(m_job$lines, m_tmpl$lines)) next
    base <- unique(lapply(bases$exact, function(b) .chunk_body(b, .qmd_chunks(b), lab)))
    base <- if (length(base) == 1L && !is.null(base[[1L]])) .mask_chunk(base[[1L]], keep, any_case)
    no_base <- function() {
      extra <- setdiff(names(m_tmpl$text), names(m_job$text))
      c(m_job$lines, if (length(extra)) paste0(.merge_mark, extra),
        .template_block(.why_no_base, .unmask_chunk(m_tmpl$lines, m_tmpl$text)))
    }
    if (is.null(base)) {
      # Without a base only code can be told apart: comments are left to the
      # template, and the study's notes above a choice to .upgrade_lines().
      if (identical(code(m_job$lines), code(m_tmpl$lines))) next
      unedited <- vapply(bases$known, function(b) {
        m <- .mask_chunk(.chunk_body(b, .qmd_chunks(b), lab), keep, any_case)
        !is.null(m) && identical(code(m$lines), code(m_job$lines))
      }, logical(1L))
      if (any(unedited)) next
      lines <- no_base()
      status <- "no base"
      n <- 1L
    } else {
      if (identical(m_job$lines, base$lines)) next
      m <- .merge3(m_job$lines, base$lines, m_tmpl$lines, "base", "template")
      r <- .resolve_conflicts(m, m_tmpl$text, names(m_job$text))
      lines <- r$lines
      status <- "merged"
      n <- r$conflicts
    }
    lines <- .unmask_chunk(lines, m_tmpl$text)
    # Two sides' changes can each parse and not together; keep the study's then.
    if (inherits(tryCatch(parse(text = lines), error = identity), "error")) {
      lines <- .unmask_chunk(no_base(), m_tmpl$text)
      status <- "not parsed"
      n <- 1L
    }
    new <- c(new[seq_len(nc$open[[k]])], lines, new[-seq_len(nc$close[[k]] - 1L)])
    regions <- rbind(data.frame(chunk = lab, status = status, conflicts = n), regions)
  }
  list(lines = new, regions = regions)
}

# Where a chunk had no base because the job's stamp names a text the archive
# does not hold, the commit its install line records, and how to read that text
# from git. Empty otherwise, and for a job with no install line, as for one
# scaffolded before the install line existed.
.no_base_note <- function(old, template) {
  stamp <- .read_stamp(old)
  install <- .read_install(old)
  if (is.null(stamp) || is.na(stamp$sha256) || is.null(install)) return(character())
  held <- tryCatch(length(.base_candidates(stamp$template, stamp$version, stamp$sha256)) > 0L, error = function(e) TRUE)
  if (held) return(character())
  said <- paste0("This job's stamp names `", stamp$template, "` from hvtiRtemplates ", stamp$version,
                 " with a text, sha256 ", substr(stamp$sha256, 1L, 12L), "..., that the archive of template texts ",
                 "does not hold.")
  if (is.na(install$sha)) {
    return(c(paste(said, "Its install line records no commit, as an install from a local source or a tarball does, so",
                   "that text can be recovered only from the copy the job was made from."), ""))
  }
  rows <- template_list()
  file <- rows$file[rows$name %in% c(stamp$template, template)][1L]
  # The commands are for pasting into a shell, and the stamp is text in the job file: a name that is not plain
  # stands as a placeholder, and every value from the job is quoted.
  name <- if (grepl("^[A-Za-z0-9_][A-Za-z0-9_.-]*$", stamp$template)) stamp$template else "TEMPLATE"
  path <- if (is.na(file)) paste0("inst/templates/FOLDER/", name, ".qmd") else
    sub("^.*/templates/", "inst/templates/", file)
  # The current file's name and the one the stamp's template name gives, as a template file is named.
  files <- unique(c(basename(path), if (name != "TEMPLATE") paste0(sub(".", "-", name, fixed = TRUE), ".qmd")))
  c(paste0(said, " Its install line records ", install$spec, ". When that commit is not on main, as for an install ",
           "from a branch or a pull request, its text was never archived; git still has it:"), "",
    paste0("    git show ", shQuote(paste0(install$sha, ":", path), type = "sh")), "",
    "That is the template's path in this install. If the template has moved or been renamed since, find its path at",
    "that commit with:", "",
    paste0("    git ls-tree -r --name-only ", shQuote(install$sha, type = "sh"), " | grep -F ",
           paste0("-e ", shQuote(files, type = "sh"), collapse = " ")), "")
}

# The report's lines on the merged chunks.
.merge_report <- function(regions, old = character(), template = NA_character_) {
  say <- function(r) {
    switch(r$status,
      merged = if (r$conflicts) {
        paste0("your edits kept; ", r$conflicts, " place", if (r$conflicts > 1L) "s", " the template changed too, ",
               "each with the template's version commented out below yours under a marker")
      } else {
        "your edits kept"
      },
      "no base" = paste("the template this job was copied from is not known, so your code was kept and the",
                        "template's chunk is commented out below it under a marker"),
      "not parsed" = paste("your edits and the template's did not parse together, so your code was kept and the",
                           "template's chunk is commented out below it under a marker"),
      "not merged" = paste("a choice there shares a line with other code, so it could not be merged: your code was",
                           "kept and the template's chunk is commented out below it under a marker")
    )
  }
  rows <- vapply(seq_len(nrow(regions)), function(i) paste0("- `", regions$chunk[[i]], "`: ", say(regions[i, ])),
                 character(1L))
  c("## Code carried", "",
    paste("Code in the `edit-*` and `optional-*` chunks is merged with the template the job was copied from. A",
          "line only you changed is kept, a line only the template changed takes the template's text, and where",
          "both changed yours is kept with the template's version commented out below it under a marker."), "",
    if (length(rows)) rows else "None.", "",
    if ("no base" %in% regions$status) .no_base_note(old, template))
}
