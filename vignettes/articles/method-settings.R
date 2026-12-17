# Reads a template's study choices into a table for the method articles: each `NAME <- value` assignment in the
# study-choices chunk, with the first sentence of the comment above it. R's own parser reads the chunk, so a value
# written over several lines and a parenthesis inside a string are handled, and an EDIT: comment after a value
# describes that setting. A setting the reader cannot describe stops the site build rather than printing a wrong
# table.
method_settings <- function(prefix, qualifier) {
  # The source tree's template when the site is built from a checkout, so the table describes the code being
  # documented rather than whatever version is installed.
  # Templates sit in the numbered folder their taxonomy names, so look in every one.
  template <- if (is.null(qualifier)) prefix else paste0(prefix, "-", qualifier)
  source_file <- Sys.glob(file.path("..", "..", "inst", "templates", "*", paste0(template, ".qmd")))
  if (length(source_file) > 1L) stop(template, " is in more than one template folder.")
  lines <- readLines(if (length(source_file)) source_file else hvtiRtemplates::template_path(prefix, qualifier))
  start <- grep("#| label: edit-study-choices", lines, fixed = TRUE)
  if (length(start) != 1L) stop(template, " has no single edit-study-choices chunk.")
  end <- start + grep("^```", lines[-seq_len(start)])[1L] - 1L
  body <- lines[(start + 1L):end]
  pd <- utils::getParseData(parse(text = body, keep.source = TRUE))
  comments <- pd[pd$token == "COMMENT" & !startsWith(pd$text, "#|"), ]
  out <- list()
  about <- ""
  last <- 0L
  own_last <- FALSE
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
    # migrate_job()'s region markers are for the converter, not the reader.
    note <- note[!grepl("^#\\s*MIGRATE-(BEGIN|END)\\b", note)]
    # An EDIT: comment at the end of the setting's own line, as in 'SEED <- 1024  # EDIT: seeds the forests.', is
    # that setting's description, and any block above it is ignored. Two settings on one line would share it; no
    # template writes them so.
    own <- comments$text[comments$line1 == pd$line2[pd$id == id] & grepl("^#\\s*EDIT:", comments$text)]
    if (length(own)) note <- own[[1L]]
    # A comment above the EDIT: line is a heading. A heading set off by an empty "#" line introduces a whole block,
    # such as "# The survival and hazard figures, ...", and goes. One that says what the EDIT: line says, as
    # "# Calibration horizon." above "# EDIT: calibration horizon.", goes too, judged by the words they share. Otherwise
    # a one-line, short EDIT:, such as "# EDIT: selection settings from the SAS job.", goes and the heading stays. A
    # longer EDIT: block keeps both.
    edit <- grep("^#\\s*EDIT:", note)
    if (length(edit) && edit[[1L]] > 1L) {
      e <- edit[[1L]]
      words <- function(x) {
        unique(strsplit(trimws(gsub("[^a-z0-9]+", " ", tolower(sub("^#\\s*(EDIT:)?", "", x)))), " ")[[1L]])
      }
      heading <- words(paste(note[seq_len(e - 1L)], collapse = " "))
      said <- words(note[[e]])
      shared <- length(intersect(heading, said)) / length(union(heading, said))
      one_line <- e == length(note) || grepl("^#\\s*EDIT:", note[[e + 1L]])
      if (grepl("^#\\s*$", note[[e - 1L]]) || shared >= 0.5) {
        note <- note[e:length(note)]
      } else if (one_line && nchar(note[[e]]) < 60L && !grepl(":\\s*$", note[[e]])) {
        note <- note[-e]
      }
    }
    if (length(note)) {
      # A line indented past "# " after a line ending in a colon is a code example, such as
      # "#   WHERE <- quote(age >= 18)": it is left out, and the colon that introduced it ends the sentence. An
      # indented line after any other line is a hanging indent and stays.
      indented <- grepl("^#\\s{2,}\\S", note)
      code <- logical(length(note))
      for (i in seq_along(note)[-1L]) {
        code[[i]] <- indented[[i]] && (code[[i - 1L]] || grepl(":\\s*$", note[[i - 1L]]))
      }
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
    } else if (top > last || own_last) {
      # A comment covers the settings directly under it, such as START, STOP and EVENT; a blank line ends it. A
      # comment at the end of one setting's line covers that setting alone.
      stop(template, ": ", name, " has no comment above it to describe it.")
    }
    out[[length(out) + 1L]] <- data.frame(Setting = name, Default = utils::getParseText(pd, kids$id[[3L]]), About = about)
    last <- pd$line2[pd$id == id]
    own_last <- length(own) > 0L
  }
  out <- do.call(rbind, out)
  # Settings that share one comment share one row.
  run <- cumsum(c(TRUE, out$About[-1L] != out$About[-nrow(out)]))
  do.call(rbind, lapply(split(out, run), function(d) {
    data.frame(Setting = paste0("`", d$Setting, "`", collapse = ", "),
               Default = paste0("`", gsub("\\s*\n\\s*", " ", d$Default), "`", collapse = ", "),
               About = method_settings_escape(d$About[[1L]]))
  }))
}

# Outside a code span, "<" and ">" are escaped, so "G<K>" or "<subject>" in a comment is not read as an HTML tag. An
# unpaired backtick opens no span (pandoc prints it as is), so the text after it is prose and is escaped too.
# dev/check-method-settings.R and tests/testthat/test-method-settings.R test it.
method_settings_escape <- function(x) {
  parts <- strsplit(x, "`", fixed = TRUE)[[1L]]
  prose <- seq_along(parts) %% 2L == 1L
  if (lengths(regmatches(x, gregexpr("`", x, fixed = TRUE))) %% 2L == 1L) prose[length(prose)] <- TRUE
  parts[prose] <- gsub(">", "&gt;", gsub("<", "&lt;", parts[prose], fixed = TRUE), fixed = TRUE)
  out <- paste(parts, collapse = "`")
  # strsplit() drops a trailing empty piece, so a closing backtick at the very end is put back.
  if (endsWith(x, "`")) paste0(out, "`") else out
}
