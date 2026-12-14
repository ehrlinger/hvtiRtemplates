# The rm converter. An rm SAS job fits a linear model with PROC REG or PROC
# GLM. It fills, as the lm converter does, only what the SAS states exactly: the
# response, the predictors when the MODEL lists plain names nothing in the job
# changes, and BY _IMPUTATION_. One thing more: a response the job's DATA step
# makes as `new = log(old)`, in one plain assignment, migrates as OUTCOME = old
# with RESPONSE_SCALE = "log", since SAS's LOG() is the natural log, as R's is.
# Any other derived response keeps its EDIT: marker. The design is in the rm
# converter spec of 2026-12-03 under dev/specs.

.rm_reasons <- c(
  model = "A PROC REG or PROC GLM MODEL or BY statement read into the study choices.",
  proc = "Part of the PROC REG or PROC GLM step; the template fits the model itself.",
  pooling = "Pools across imputations; the template pools the fits itself.",
  subset = paste(
    "Fits the model to a subset of the rows; the template fits it to the rows DATASET, ANALYSIS_SET and WHERE",
    "choose, so set them to the same subset."
  ),
  dormant = paste(
    "A PROC REG or PROC GLM inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run,",
    "so it was not read."
  ),
  other = paste(
    "Not translated. A column this job derives must be in the dataset DATASET names, and a subset belongs in",
    "WHERE or an analysis set."
  )
)

# One PROC REG or PROC GLM step as the choices it states: the response, the
# effects, whether it runs by _IMPUTATION_, and why its effects are not an exact
# predictor list ("" when they are). `bad` is a reason nothing in the step can
# migrate.
.rm_read_step <- function(text, low, derived) {
  out <- list(data = "", response = NA_character_, effects = character(), imputation = FALSE, inexact = "", bad = "",
              options = "", class_vars = character(), statements = character())
  models <- which(startsWith(low, "model "))
  if (length(models) != 1L) {
    out$bad <- "has no MODEL statement, or more than one"
    return(out)
  }
  # One response, unlabeled: a list of responses or a labeled MODEL does not read.
  model <- regmatches(low[[models]], regexec("^model\\s+([a-z_][a-z0-9_]*)\\s*=(.*)$", low[[models]]))[[1L]]
  if (!length(model)) {
    out$bad <- "has a MODEL statement the converter cannot read, such as one with several responses"
    return(out)
  }
  others <- setdiff(low[-1L], low[models])
  if (any(grepl("^(repeated|random|absorb|restrict)\\b", others))) {
    out$bad <- "fits repeated measures, a random or absorbed effect or a restricted model (REPEATED, RANDOM, ABSORB or RESTRICT)"
    return(out)
  }
  if (any(startsWith(others, "&"))) {
    out$bad <- "has a statement made of a macro variable, which may weight, subset or change the fit"
    return(out)
  }
  # PROC REG's interactive statements change the model after its MODEL statement.
  if (any(grepl("^(add|delete|reweight|refit)\\b", others))) {
    out$bad <- "changes the model after its MODEL statement (ADD, DELETE, REWEIGHT or REFIT)"
    return(out)
  }
  out$response <- model[[2L]]
  # Fits of one model to different datasets are fits to different cohorts.
  # Its options, such as WHERE=, go with it.
  keyed <- .sas_lower_code(text)
  out$data <- regmatches(keyed[[1L]], regexpr("\\bdata\\s*=.*$", keyed[[1L]]))
  parts <- regmatches(model[[3L]], regexpr("/", model[[3L]]), invert = TRUE)[[1L]]
  effects <- strsplit(trimws(parts[[1L]]), "\\s+")[[1L]]
  options <- if (length(parts) > 1L) parts[[2L]] else ""
  out$options <- options
  by <- grep("^by\\b", others, value = TRUE)
  by_vars <- unlist(strsplit(trimws(sub("^by\\b", "", by)), "\\s+"))
  out$imputation <- "_imputation_" %in% by_vars
  if (any(by_vars != "_imputation_")) {
    out$bad <- "fits one model per BY group, which the template does not"
    return(out)
  }
  # Quoted values go first, so a / or ) inside one cannot cut the list.
  class_vars <- unlist(lapply(grep("^class\\b", others, value = TRUE), function(s) {
    s <- gsub("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", "''", sub("^class\\b", "", s), perl = TRUE)
    s <- gsub("\\([^)]*\\)", " ", sub("/.*$", "", s))
    strsplit(trimws(s), "\\s+")[[1L]]
  }))
  # _ALL_, _NUMERIC_ and _CHARACTER_ name lists of columns, not a column.
  class_read <- all(grepl("^[a-z_][a-z0-9_]*$", class_vars)) && !any(class_vars %in% c("_all_", "_numeric_", "_character_"))
  plain <- grepl("^[a-z][a-z0-9_]*$", effects) & make.names(effects) == effects
  out$effects <- effects
  out$class_vars <- sort(unique(class_vars))
  # Quoted values keep their case: SAS compares them by it.
  keyed_others <- keyed[-1L][!low[-1L] %in% low[models]]
  # Titles, footnotes and system options, which RUN and QUIT leave in place, do not change the fit.
  out$statements <- sort(unique(keyed_others[!grepl("^(ods|output|run|quit|by|plot|title[0-9]*|footnote[0-9]*|options)\\b",
                                                    tolower(keyed_others))]))
  out$inexact <- if (!length(effects) || !all(nzchar(effects))) {
    "the MODEL lists no effects"
  } else if (!all(plain)) {
    "the MODEL holds an effect that is not a plain column name: an interaction, a nested effect or a macro variable"
  } else if (grepl("&", options, fixed = TRUE)) {
    "the MODEL options are set through a macro variable, which may select the effects or drop the intercept"
  } else if (grepl("\\b(include|start|stop|slentry|sle|slstay|sls|groups)\\s*=", options) ||
               grepl("\\bselection\\s*=\\s*(?!none\\b)", options, perl = TRUE)) {
    "the MODEL selects its effects (SELECTION= and the like), so its list is the candidates, not the model"
  } else if (grepl("\\bnoint\\b", options) || any(grepl("^(weight|freq)\\b", others))) {
    "the step fits a model the template does not: NOINT, WEIGHT or FREQ"
  } else if (!class_read) {
    "a CLASS statement names its variables through a macro variable or a range, which the converter cannot read"
  } else if (any(grepl("^var\\b", others)) || length(setdiff(class_vars, effects))) {
    "a VAR statement or a CLASS variable outside the MODEL drops the rows missing it, so the SAS fit rows the template does not"
  } else if (any(effects %in% class_vars)) {
    "a predictor is in a CLASS statement, which SAS reads as categories and R reads as numbers unless it is a factor"
  } else if ("*" %in% derived || any(effects %in% derived)) {
    "a predictor is derived, renamed or read in by a DATA step of this job, so the master's column is not the one modeled"
  } else {
    ""
  }
  out
}

# The response the template models, from the SAS one: list(outcome, scale), or
# a string saying why it does not migrate, from the writes of the statements
# before the fit. A response no step assigns is the master's column; one
# assigned once, unconditioned, as log() of a master column is that column on
# the log scale. An assignment inside a DO block, a %MACRO definition, a %DO
# block or after %THEN or %ELSE may not run for every row, or at all.
.rm_response <- function(response, walk, before, data) {
  writes <- walk$writes[seq_len(before)]
  low <- walk$low[seq_len(before)]
  derived <- unlist(writes)
  if ("*" %in% derived) {
    return(paste("a DATA step reads another dataset, renames or writes through an array, so the response may not be",
                 "the master's column"))
  }
  at <- which(vapply(writes, function(w) response %in% w, logical(1L)))
  if (!length(at)) return(list(outcome = response, scale = "identity"))
  log_of <- regmatches(low[at], regexec(paste0("^", response, "\\s*=\\s*log\\s*\\(\\s*([a-z_][a-z0-9_]*)\\s*\\)$"), low[at]))
  source <- if (length(at) == 1L && length(log_of[[1L]])) log_of[[1L]][[2L]] else NA_character_
  conditioned <- length(at) == 1L && !.sas_plain_write(walk, at, before, data)
  if (is.na(source) || source %in% derived || conditioned) {
    return(paste0("the response ", response, " is made by a DATA step of this job, other than as log() of a column ",
                  "of the dataset in one unconditioned assignment, so the master's column and its scale are not stated"))
  }
  list(outcome = source, scale = "log")
}

# How many DATA-step DO blocks are open at statement `at`, counted from its
# step's first statement.
.rm_do_depth <- function(low, step, at) {
  depth <- 0L
  for (i in which(step == step[[at]] & seq_along(low) < at)) {
    # SELECT opens a block its END closes, as DO does.
    if (grepl("(^|\\b(then|else|otherwise)\\s+|^when\\b.*\\s)(do|select)\\b", low[[i]])) depth <- depth + 1L
    if (grepl("^end$", low[[i]])) depth <- depth - 1L
  }
  depth
}

# Whether assignment `at`, before statement `before`, writes every row the fit
# reads: outside any DO or SELECT block, %MACRO definition or %IF, after no
# OUTPUT, RETURN, STOP, LINK or GOTO in its step, and in a DATA step whose
# output reaches the fit's dataset (`data`, the fit's "data=..." text).
.sas_plain_write <- function(walk, at, before, data) {
  low <- walk$low[seq_len(before)]
  step <- walk$step[seq_len(before)]
  earlier <- low[step == step[[at]] & seq_along(low) < at]
  flow <- any(grepl("(^|\\b(then|else)\\s+)(output|return|stop|link|goto)\\b", earlier))
  .rm_do_depth(low, step, at) == 0L && !flow && !.ac_conditional(walk$joined, walk$st$offset[[at]]) &&
    .rm_feeds(walk, at, before, data)
}

# Whether the DATA step holding statement `at` writes the dataset the fit
# reads: its DATA= (`data`, the step's "data=..." text, "" when absent), with
# or without WORK., or with no DATA= the last DATA step before the fit. Each
# later DATA step that writes that dataset must read it first (SET it), so the
# derived column is carried through rather than replaced.
.rm_feeds <- function(walk, at, before, data) {
  bare <- function(x) sub("^work\\.", "", x)
  outputs_of <- function(i) {
    head <- gsub("\\([^)]*\\)", " ", sub("^data\\b", "", walk$head[[i]]))
    bare(strsplit(trimws(head), "\\s+")[[1L]])
  }
  steps <- walk$step[seq_len(before)]
  data_steps <- unique(steps[startsWith(walk$head[seq_len(before)], "data")])
  if (!nzchar(data)) return(identical(walk$step[[at]], max(data_steps)))
  dataset <- bare(trimws(sub("\\(.*$", "", sub("^data\\s*=\\s*", "", data))))
  if (!dataset %in% outputs_of(at)) return(FALSE)
  for (s in data_steps[data_steps > walk$step[[at]]]) {
    if (!dataset %in% outputs_of(s)) next
    sets <- grep("^set\\b", walk$low[which(steps == s)], value = TRUE)
    source <- bare(trimws(sub("\\(.*$", "", sub("^set\\s+", "", sets[1L]))))
    if (!length(sets) || !identical(source, dataset)) return(FALSE)
  }
  TRUE
}

# SAS code lowercased outside its quoted values, which SAS compares by case.
.sas_lower_code <- function(x) {
  vapply(x, function(s) {
    q <- gregexpr("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", s, perl = TRUE)[[1L]]
    if (q[[1L]] == -1L) return(tolower(s))
    ends <- q + attr(q, "match.length") - 1L
    out <- ""
    pos <- 1L
    for (k in seq_along(q)) {
      out <- paste0(out, tolower(substr(s, pos, q[[k]] - 1L)), substr(s, q[[k]], ends[[k]]))
      pos <- ends[[k]] + 1L
    }
    paste0(out, tolower(substr(s, pos, nchar(s))))
  }, "", USE.NAMES = FALSE)
}

# A reason the fitting steps cannot be read as one fit because a step between
# the first and the last may change the rows or columns they read, or "".
.sas_fits_apart <- function(walk) {
  if (length(walk$starts) < 2L) return("")
  between <- seq.int(min(walk$starts), max(walk$starts))
  changed <- startsWith(walk$head[between], "data") | vapply(walk$writes[between], function(w) "*" %in% w, logical(1L))
  if (any(changed)) "A DATA step or a dataset-writing PROC between the fits may change what they read" else ""
}

# What each source line is to a converter that reads one kind of fit: "model"
# for a fitting step's statements the converter reads (`read`, a regular
# expression), "proc" for its others, "subset" for a WHERE in it, "dormant" for
# a fitting step that may not run, "pooling" for PROC MIANALYZE and "other" for
# the rest. A line holding several statements takes the most telling kind.
.sas_fit_lines <- function(walk, n_lines, read) {
  st <- walk$st
  low <- walk$low
  kind <- rep("other", nrow(st))
  kind[walk$fits] <- "proc"
  kind[walk$fits & grepl(read, low)] <- "model"
  kind[walk$fits & (grepl("^where\\b", low) | grepl("\\(\\s*where\\s*=", low))] <- "subset"
  kind[walk$step %in% walk$starts[!walk$live]] <- "dormant"
  kind[grepl("^proc\\s+mianalyze\\b", walk$head)] <- "pooling"
  line_kind <- rep("", n_lines)
  rank <- c(pooling = 1L, model = 2L, proc = 3L, other = 4L, subset = 5L, dormant = 6L)
  for (i in seq_len(nrow(st))) {
    for (l in seq.int(st$first[[i]], st$last[[i]])) {
      if (!nzchar(line_kind[[l]]) || rank[[kind[[i]]]] > rank[[line_kind[[l]]]]) line_kind[[l]] <- kind[[i]]
    }
  }
  line_kind
}

# A study choice in a migrated region, set to `value` with `note` beside it. An
# EDIT: marker in the comment above the choice is met by it, so the comment
# stays as its description without the marker.
.region_set <- function(region, name, value, note) {
  at <- grep(paste0("^", name, " <- "), region)
  region[[at]] <- paste0(formatC(paste(name, "<-", value), width = -42L), " # ", note)
  j <- at - 1L
  while (j >= 1L && startsWith(region[[j]], "#")) {
    if (startsWith(region[[j]], "# EDIT: ")) {
      rest <- substring(region[[j]], 9L)
      region[[j]] <- paste0("# ", toupper(substr(rest, 1L, 1L)), substring(rest, 2L))
    }
    j <- j - 1L
  }
  region
}

# A study choice left at the template's value, with a marker above it saying why.
.region_hold <- function(region, name, reason) {
  at <- grep(paste0("^", name, " <- "), region)[[1L]]
  append(region, paste0("# EDIT: ", name, " keeps the template's value: ", reason, "."), at - 1L)
}

.migrate_rm <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  code <- .sas_mask_comments(inline$source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"
  begin <- match("# MIGRATE-BEGIN: rm-model", trimws(template))
  end <- match("# MIGRATE-END: rm-model", trimws(template))
  region <- template[seq.int(begin + 1L, end - 1L)]

  walk <- .sas_proc_walk(code, "reg|glm")
  st <- walk$st
  low <- walk$low
  step <- walk$step
  starts <- walk$starts
  live <- walk$live
  steps <- lapply(starts[live], function(s) {
    at <- which(step == s & !grepl("^(run|quit)$", low))
    .rm_read_step(st$text[at], low[at], walk$derived)
  })

  # The report: the read steps' MODEL and BY lines, the pooling step ignored.
  line_kind <- .sas_fit_lines(walk, length(text), "^(model|by)\\b")
  listed <- nzchar(trimws(text)) & !withheld & !comment
  pick <- function(k) which(listed & line_kind %in% k)
  ignored <- rbind(row(which(comment), text[comment], "Comment."),
                   row(pick("pooling"), text[pick("pooling")], .rm_reasons[["pooling"]]))
  unresolved <- do.call(rbind, lapply(c("proc", "other", "subset", "dormant"), function(k) {
    row(pick(k), text[pick(k)], .rm_reasons[[k]])
  }))
  result <- function(lines, translated, extra = NULL) {
    unresolved <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = c("rm-model" = paste(lines, collapse = "\n")), translated = translated,
                            unresolved = unresolved[order(unresolved$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  model_rows <- row(pick("model"), text[pick("model")], .rm_reasons[["model"]])
  refuse <- function(reason) {
    result(region, model_rows[0L, ], rbind(
      row(model_rows$line, model_rows$text, "A PROC REG or PROC GLM MODEL or BY statement; not migrated, see below."),
      row(NA_integer_, "PROC REG or PROC GLM", paste0(reason, ", so the model choices keep the template's values and ",
                                                      "their EDIT: markers."))
    ))
  }
  if (!length(steps)) {
    return(refuse(if (length(starts)) {
      "No PROC REG or PROC GLM known to run was found"
    } else {
      "No PROC REG or PROC GLM was found"
    }))
  }
  if (any(!live)) {
    return(refuse(paste("A PROC REG or PROC GLM inside a %MACRO definition, a %DO block or after %THEN or %ELSE may",
                        "be the job's model")))
  }
  macros <- regmatches(tolower(walk$joined), gregexpr("%[a-z_][a-z0-9_]*", tolower(walk$joined)))[[1L]]
  if (any(!substring(macros, 2L) %in% .lm_macro_statements)) {
    return(refuse("The job calls a macro or %INCLUDEs code, which may fit a model the converter cannot see"))
  }
  bad <- vapply(steps, `[[`, "", "bad")
  if (any(nzchar(bad))) return(refuse(paste("A PROC REG or PROC GLM", bad[nzchar(bad)][[1L]])))
  shape <- c("data", "response", "effects", "imputation", "inexact", "options", "class_vars", "statements")
  if (length(unique(lapply(steps, function(s) s[shape]))) > 1L) {
    return(refuse(paste("The job fits PROC REG or PROC GLM more than once with different models or datasets, and which",
                        "one this job replaces is the author's choice")))
  }
  apart <- .sas_fits_apart(walk)
  if (nzchar(apart)) return(refuse(apart))
  fit <- steps[[1L]]

  # Only a step that runs before the fit can make the response it models.
  response <- .rm_response(fit$response, walk, min(starts) - 1L, fit$data)
  if (is.character(response)) {
    region <- .region_hold(region, "OUTCOME", response)
    unresolved <- rbind(unresolved, row(NA_integer_, "OUTCOME", paste0(
      "OUTCOME and RESPONSE_SCALE were not migrated: ", response, "."
    )))
  } else {
    note <- if (response$scale == "log") paste0("the SAS MODEL response ", fit$response, ", log() of this.") else
      "from the SAS MODEL response."
    region <- .region_set(region, "OUTCOME", encodeString(response$outcome, quote = '"'), note)
    scale_note <- if (response$scale == "log") paste0("the SAS DATA step made ", fit$response, " as log().") else
      "the SAS modeled the response as it was read."
    region <- .region_set(region, "RESPONSE_SCALE", encodeString(response$scale, quote = '"'), scale_note)
  }
  if (nzchar(fit$inexact)) {
    region <- .region_hold(region, "PREDICTORS", fit$inexact)
    unresolved <- rbind(unresolved, row(NA_integer_, "PREDICTORS", paste0(
      "PREDICTORS was not migrated: ", fit$inexact, "."
    )))
  } else {
    predictors <- paste0("c(", paste(encodeString(fit$effects, quote = '"'), collapse = ", "), ")")
    region <- .region_set(region, "PREDICTORS", predictors, "from the SAS MODEL statement.")
  }
  imputation <- if (fit$imputation) "\"_imputation_\"" else "NULL"
  source_note <- if (fit$imputation) "from the SAS BY _IMPUTATION_." else "the SAS fit one dataset, with no BY _IMPUTATION_."
  region <- .region_set(region, "IMPUTATION", imputation, source_note)
  tryCatch(parse(text = region), error = function(e) {
    stop("Generated rm-model region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  result(region, model_rows)
}
