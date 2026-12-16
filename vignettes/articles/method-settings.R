# Reads a template's study choices into a table for the method articles. Each setting is a line `NAME <- value`,
# aligned or not, in the study-choices chunk; its description is the first sentence of the comment above it.
method_settings <- function(prefix, qualifier) {
  # The source tree's template when the site is built from a checkout, so the table describes the
  # code being documented rather than whatever version is installed.
  source_file <- file.path("..", "..", "inst", "templates", "30_analyses", paste0(prefix, "-", qualifier, ".qmd"))
  lines <- readLines(if (file.exists(source_file)) source_file else hvtiRtemplates::template_path(prefix, qualifier))
  # A value written over several lines is joined until its parentheses balance.
  depth <- function(x) lengths(regmatches(x, gregexpr("\\(", x))) - lengths(regmatches(x, gregexpr("\\)", x)))
  start <- grep("#| label: edit-study-choices", lines, fixed = TRUE)
  end <- start + grep("^```", lines[-seq_len(start)])[1L] - 1L
  out <- list()
  note <- character()
  about <- ""
  body <- lines[start:end]
  i <- 0L
  while (i < length(body)) {
    i <- i + 1L
    line <- body[[i]]
    if (grepl("^[A-Z][A-Z0-9_]*\\s+<- ", line)) {
      while (depth(line) > 0L && i < length(body)) {
        i <- i + 1L
        line <- paste(line, trimws(body[[i]]))
      }
    }
    if (grepl("^#", line) && !grepl("^#\\|", line)) {
      note <- c(note, sub("^#\\s*", "", line))
    } else if (grepl("^[A-Z][A-Z0-9_]*\\s+<- ", line)) {
      # A comment can cover several settings in a row, such as START, STOP and EVENT.
      if (length(note)) {
        text <- sub("^EDIT:\\s*", "", paste(note, collapse = " "))
        about <- trimws(sub("^(.*?\\.)\\s.*$", "\\1", paste0(text, " "), perl = TRUE))
        # A name such as randomForestSRC keeps its case; only a plain lowercase word is capitalized.
        if (grepl("^[a-z]+\\b", about) && !grepl("^[a-z]+[A-Z]", about)) substr(about, 1L, 1L) <- toupper(substr(about, 1L, 1L))
      }
      out[[length(out) + 1L]] <- data.frame(Setting = sub("\\s+<- .*$", "", line),
                                            Default = sub("^[A-Z][A-Z0-9_]*\\s+<- ", "", line),
                                            About = about)
      note <- character()
    } else if (!nzchar(trimws(line))) {
      next
    } else {
      note <- character()
    }
  }
  out <- do.call(rbind, out)
  # Settings that share one comment share one row.
  run <- cumsum(c(TRUE, out$About[-1L] != out$About[-nrow(out)]))
  do.call(rbind, lapply(split(out, run), function(d) {
    data.frame(Setting = paste0("`", d$Setting, "`", collapse = ", "),
               Default = paste0("`", d$Default, "`", collapse = ", "), About = d$About[[1L]])
  }))
}
