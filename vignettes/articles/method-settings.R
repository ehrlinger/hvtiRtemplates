# Reads a template's study choices into a table for the method articles: each `NAME <- value` assignment in the
# study-choices chunk, with the first sentence of the comment above it. R's own parser reads the chunk, so a value
# written over several lines, a parenthesis inside a string and a comment after a value are all handled. A setting
# the reader cannot describe stops the site build rather than printing a wrong table.
method_settings <- function(prefix, qualifier) {
  # The source tree's template when the site is built from a checkout, so the table describes the code being
  # documented rather than whatever version is installed.
  source_file <- file.path("..", "..", "inst", "templates", "30_analyses", paste0(prefix, "-", qualifier, ".qmd"))
  lines <- readLines(if (file.exists(source_file)) source_file else hvtiRtemplates::template_path(prefix, qualifier))
  start <- grep("#| label: edit-study-choices", lines, fixed = TRUE)
  if (length(start) != 1L) stop(prefix, "-", qualifier, " has no single edit-study-choices chunk.")
  end <- start + grep("^```", lines[-seq_len(start)])[1L] - 1L
  body <- lines[(start + 1L):end]
  pd <- utils::getParseData(parse(text = body, keep.source = TRUE))
  comments <- pd[pd$token == "COMMENT" & !startsWith(pd$text, "#|"), ]
  out <- list()
  about <- ""
  last <- 0L
  for (id in pd$id[pd$parent == 0L & pd$token == "expr"]) {
    kids <- pd[pd$parent == id, ]
    kids <- kids[order(kids$line1, kids$col1), ]
    name <- if (nrow(kids)) utils::getParseText(pd, kids$id[[1L]]) else ""
    first <- pd$line1[pd$id == id]
    if (nrow(kids) != 3L || kids$token[[2L]] != "LEFT_ASSIGN" || !grepl("^[A-Z][A-Z0-9_]*$", name)) {
      last <- pd$line2[pd$id == id]
      next
    }
    # The comment that describes a setting is the block directly above it: one separated by a blank line belongs to
    # what comes before, such as a commented-out alternative setting.
    blank <- which(!nzchar(trimws(body[seq_len(first - 1L)])))
    top <- max(c(last, blank[blank > last]))
    note <- comments$text[comments$line1 > top & comments$line1 < first]
    if (length(note)) {
      # A line indented past "# " is a code example, such as "#   WHERE <- quote(age >= 18)": it is left out, and
      # the colon that introduced it ends the sentence.
      code <- grepl("^#\\s{2,}\\S", note)
      note <- sub("^#\\s*", "", note)
      intro <- which(c(code[-1L], FALSE) & !code)
      note[intro] <- sub(":\\s*$", ".", note[intro])
      text <- sub("^EDIT:\\s*", "", paste(note[!code], collapse = " "))
      # A sentence ends at a full stop and a space, but not inside "e.g." or "i.e.".
      sentences <- strsplit(text, "(?<!e\\.g\\.)(?<!i\\.e\\.)(?<=\\.)\\s+", perl = TRUE)[[1L]]
      # A short first sentence, such as "Observed against expected.", says little alone, so the next one joins it.
      about <- if (nchar(sentences[[1L]]) < 50L && length(sentences) > 1L) paste(sentences[1:2], collapse = " ") else
        sentences[[1L]]
      # A name such as randomForestSRC keeps its case; a plain lowercase word is capitalized.
      if (grepl("^[a-z]+\\b", about) && !grepl("^[a-z]+[A-Z]", about)) {
        substr(about, 1L, 1L) <- toupper(substr(about, 1L, 1L))
      }
    } else if (top > last) {
      # A comment covers the settings directly under it, such as START, STOP and EVENT; a blank line ends it.
      stop(prefix, "-", qualifier, ": ", name, " has no comment above it to describe it.")
    }
    out[[length(out) + 1L]] <- data.frame(Setting = name, Default = utils::getParseText(pd, kids$id[[3L]]), About = about)
    last <- pd$line2[pd$id == id]
  }
  out <- do.call(rbind, out)
  # Settings that share one comment share one row.
  run <- cumsum(c(TRUE, out$About[-1L] != out$About[-nrow(out)]))
  do.call(rbind, lapply(split(out, run), function(d) {
    data.frame(Setting = paste0("`", d$Setting, "`", collapse = ", "),
               Default = paste0("`", gsub("\\s*\n\\s*", " ", d$Default), "`", collapse = ", "), About = d$About[[1L]])
  }))
}
