# The coverage check for the reading notes (dev/specs/2026-12-12-report-guide-design.md).
# A template is added to GUIDED_TEMPLATES in the pull request that writes its notes.

GUIDED_TEMPLATES <- list(c("rhf", "fit"), c("rhf", "explain"))  # nolint: object_name_linter.

GUIDE_PARTS <- c("**Why it's here.**", "**What to look for.**", "**Warning signs.**")  # nolint: object_name_linter.

# One entry per figure or table chunk that is not followed, before the next
# chunk or heading, by an asis note with echo = .job$show_guide holding the three
# required parts. Empty when every one has its note.
guide_note_gaps <- function(lines) {
  starts <- grep("^```\\{", lines)
  fences <- grep("^```\\s*$", lines)
  ends <- vapply(starts, function(s) {
    e <- fences[fences > s]
    if (length(e)) e[[1L]] else length(lines)
  }, numeric(1L))
  labels <- vapply(seq_along(starts), function(i) {
    hit <- regmatches(lines[starts[[i]]:ends[[i]]],
                      regexpr("(?<=^#\\| label: )\\S+", lines[starts[[i]]:ends[[i]]], perl = TRUE))
    if (length(hit)) hit[[1L]] else NA_character_
  }, character(1L))
  gaps <- character()
  for (i in which(grepl("^(fig|tbl)-", labels))) {
    label <- labels[[i]]
    if (i == length(starts)) {
      gaps <- c(gaps, paste0(label, ": no note follows it"))
      next
    }
    between <- if (starts[[i + 1L]] - ends[[i]] > 1L) lines[(ends[[i]] + 1L):(starts[[i + 1L]] - 1L)] else character()
    if (any(grepl("^#{1,6} ", between))) {
      gaps <- c(gaps, paste0(label, ": a heading comes before its note"))
      next
    }
    if (!grepl("^```\\{asis, echo = \\.job\\$show_guide\\}\\s*$", lines[[starts[[i + 1L]]]])) {
      gaps <- c(gaps, paste0(label, ": the next chunk is not its note"))
      next
    }
    body <- lines[starts[[i + 1L]]:ends[[i + 1L]]]
    missing <- GUIDE_PARTS[!vapply(GUIDE_PARTS, function(p) any(grepl(p, body, fixed = TRUE)), logical(1L))]
    if (length(missing)) gaps <- c(gaps, paste0(label, ": its note lacks ", paste(missing, collapse = ", ")))
  }
  gaps
}
