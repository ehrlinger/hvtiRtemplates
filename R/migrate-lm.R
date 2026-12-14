# The lm converter. An lm SAS job fits PROC LOGISTIC. It fills only what the
# SAS states exactly: the response, the predictors when the MODEL lists plain
# names nothing in the job changes, and BY _IMPUTATION_. The levels never
# migrate: event=, ref= and descending name SAS formatted values and
# orderings, which the R data's values need not match. A partial port that
# fits a plausible but different model is the danger the lm family design
# recorded (dev/specs/2026-09-21-lm-template-family-design.md section 7), so
# everything not exact keeps its EDIT: marker. The design is in the lm
# converter spec of 2026-12-01 under dev/specs.

# Macro language statements and functions; any other %name is a call.
.lm_macro_statements <- c("macro", "mend", "let", "put", "if", "then", "else", "do", "to", "by", "end", "global", "local",
                          "str", "nrstr",
                          "quote", "nrquote", "bquote", "nrbquote", "superq", "eval", "sysevalf", "sysfunc", "qsysfunc",
                          "upcase", "lowcase", "substr", "scan", "index", "length", "symdel", "sysexec", "abort",
                          "return", "goto", "until", "while")

.lm_reasons <- c(
  model = "A PROC LOGISTIC MODEL or BY statement read into the study choices.",
  proc = "Part of the PROC LOGISTIC step; the template fits the model itself.",
  pooling = "Pools across imputations; the template pools the fits itself.",
  subset = paste(
    "Fits the model to a subset of the rows; the template fits it to the rows DATASET, ANALYSIS_SET and WHERE",
    "choose, so set them to the same subset."
  ),
  dormant = paste(
    "A PROC LOGISTIC inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run,",
    "so it was not read."
  ),
  other = paste(
    "Not translated. A column this job derives must be in the dataset DATASET names, and a subset belongs in",
    "WHERE or an analysis set."
  )
)

# One PROC LOGISTIC step as the choices it states: the response, its options
# as written, the effects, whether it runs by _IMPUTATION_, its family, and
# why its effects are not an exact predictor list ("" when they are). `bad`
# is a reason nothing in the step can migrate.
.lm_read_step <- function(text, low, derived) {
  out <- list(response = NA_character_, response_options = "", effects = character(), imputation = FALSE,
              nominal = FALSE, descending = FALSE, inexact = "", bad = "", options = "", class_vars = character(),
              statements = character())
  head <- low[[1L]]
  if (grepl("&", head, fixed = TRUE)) {
    out$bad <- "sets its PROC LOGISTIC options through a macro variable, which may subset the data or order the levels"
    return(out)
  }
  out$descending <- grepl("(^|\\s)desc(ending)?(\\s|$)", head)
  models <- which(startsWith(low, "model "))
  if (length(models) != 1L) {
    out$bad <- "has no MODEL statement, or more than one"
    return(out)
  }
  pattern <- "^model\\s+([A-Za-z_][A-Za-z0-9_]*)\\s*(\\(([^)]*)\\))?\\s*(/\\s*[A-Za-z_][A-Za-z0-9_]*)?\\s*=(.*)$"
  model <- regmatches(text[[models]], regexec(pattern, text[[models]], ignore.case = TRUE, perl = TRUE))[[1L]]
  if (!length(model)) {
    out$bad <- "has a MODEL statement the converter cannot read"
    return(out)
  }
  if (nzchar(model[[5L]])) {
    out$bad <- "uses events/trials syntax, which the template does not fit"
    return(out)
  }
  out$response <- tolower(model[[2L]])
  out$response_options <- model[[4L]]
  if (grepl("\\bdesc(ending)?\\b", tolower(model[[4L]]))) out$descending <- TRUE
  parts <- regmatches(model[[6L]], regexpr("/", model[[6L]]), invert = TRUE)[[1L]]
  effects <- strsplit(trimws(tolower(parts[[1L]])), "\\s+")[[1L]]
  options <- if (length(parts) > 1L) tolower(parts[[2L]]) else ""
  out$options <- options
  out$nominal <- grepl("\\blink\\s*=\\s*glogit\\b", options)
  link <- regmatches(options, regexec("\\blink\\s*=\\s*([a-z]+)", options))[[1L]]
  if (length(link) && !link[[2L]] %in% c("logit", "clogit", "glogit")) {
    out$bad <- "fits a link other than the logit, which the template does not"
    return(out)
  }
  if (grepl("\\b(firth|unequalslopes|equalslopes)\\b", options)) {
    out$bad <- "fits a penalized or partial proportional odds model, which the template does not"
    return(out)
  }
  others <- setdiff(low[-1L], low[models])
  if (any(startsWith(others, "&"))) {
    out$bad <- "has a statement made of a macro variable, which may weight, subset or change the fit"
    return(out)
  }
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
  class_read <- all(grepl("^[a-z_][a-z0-9_]*$", class_vars)) && !any(class_vars %in% c("_all_", "_numeric_", "_character_"))
  plain <- grepl("^[a-z][a-z0-9_]*$", effects) & make.names(effects) == effects
  out$effects <- effects
  out$class_vars <- sort(unique(class_vars))
  out$statements <- sort(others[!grepl("^(ods|output|run|quit|by)\\b", others)])
  out$inexact <- if (!length(effects) || !all(nzchar(effects))) {
    "the MODEL lists no effects"
  } else if (!all(plain)) {
    "the MODEL holds an effect that is not a plain column name: an interaction, a nested effect or a macro variable"
  } else if (grepl("&", options, fixed = TRUE)) {
    "the MODEL options are set through a macro variable, which may select the effects or drop the intercept"
  } else if (grepl("\\b(selection|include|start|stop|slentry|sle|slstay|sls)\\s*=", options)) {
    "the MODEL selects its effects (SELECTION= and the like), so its list is the candidates, not the model"
  } else if (grepl("\\bnoint\\b|\\boffset\\s*=", options) || any(grepl("^(weight|freq|strata|exact)\\b", others))) {
    "the step fits a model the template does not: NOINT, OFFSET=, WEIGHT, FREQ, STRATA or EXACT"
  } else if (any(grepl("^effect\\b", others))) {
    "an EFFECT statement builds a MODEL effect (a spline or polynomial) that is not a column of the dataset"
  } else if (!class_read) {
    "a CLASS statement names its variables through a macro variable, a range or a list such as _ALL_, which the converter cannot read"
  } else if (any(effects %in% class_vars)) {
    "a predictor is in a CLASS statement, which SAS reads as categories and R reads as numbers unless it is a factor"
  } else if ("*" %in% derived || any(effects %in% derived)) {
    "a predictor is derived, renamed or read in by a DATA step of this job, so the master's column is not the one modeled"
  } else {
    ""
  }
  out
}

# The statements of a SAS job, each with the DATA or PROC step it belongs to,
# for a converter that reads one kind of fit (`proc`, a regular expression for
# the PROC's name). Returns the statements, their lowercase text, each one's step
# (its first statement's index, 0 outside a step) and that step's head, which
# statements belong to a fitting step, the fitting steps' starts and whether
# each can be seen to run, and every column a DATA step or a dataset-writing PROC
# may assign ("*" for any).
.sas_proc_walk <- function(code, proc) {
  st <- .bd_statements(code)
  low <- tolower(st$text)
  n <- nrow(st)
  step <- integer(n)
  head <- character(n)
  current <- 0L
  current_head <- ""
  for (i in seq_len(n)) {
    if (grepl("^(data|proc)\\b", low[[i]])) {
      current <- i
      current_head <- low[[i]]
    }
    step[[i]] <- current
    head[[i]] <- current_head
    # PROC REG and PROC GLM are interactive: RUN runs what came before, and the
    # step reads more statements until QUIT or the next step.
    if (grepl("^(run|quit)$", low[[i]]) && !(low[[i]] == "run" && grepl("^proc\\s+(reg|glm)\\b", current_head))) {
      current <- 0L
      current_head <- ""
    }
  }
  joined <- paste(code, collapse = "\n")
  fits <- grepl(paste0("^proc\\s+(", proc, ")\\b"), head)
  starts <- unique(step[fits])
  live <- !vapply(starts, function(s) .ac_conditional(joined, st$offset[[s]]), logical(1L))
  # A DATA step's first SET is its source; any other write may change a column.
  writes <- lapply(seq_len(n), function(i) {
    # A PROC that writes a dataset (RANK, STANDARD, SQL) may replace a column.
    if (grepl("^proc\\b", head[[i]]) && !fits[[i]] && !grepl("^proc\\s+mianalyze\\b", head[[i]]) &&
          (grepl("\\bout\\s*=", low[[i]]) || grepl("^proc\\s+sql\\b", head[[i]]))) {
      return("*")
    }
    if (!startsWith(head[[i]], "data") || grepl("^(data|run)\\b", low[[i]])) return(character())
    if (grepl("\\brename\\s*=", low[[i]])) return("*")
    if (grepl("^set\\b", low[[i]]) && !any(grepl("^set\\b", low[step == step[[i]] & seq_len(n) < i]))) return(character())
    # SELECT's WHEN and OTHERWISE assign under a condition: what follows them is
    # read as a statement of its own, and a WHEN whose condition cannot be
    # told from it may assign any column.
    if (grepl("^(when|otherwise)\\b", low[[i]])) {
      rest <- sub("^otherwise\\s*", "", sub("^when\\s*\\([^()]*\\)\\s*", "", low[[i]]))
      if (grepl("^when\\b", rest)) return("*")
      return(if (nzchar(rest)) .bd_writes(rest) else character())
    }
    .bd_writes(low[[i]])
  })
  list(st = st, low = low, step = step, head = head, joined = joined, fits = fits, starts = starts, live = live,
       writes = writes, derived = unlist(writes))
}

.migrate_lm <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  code <- .sas_mask_comments(inline$source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"
  begin <- match("# MIGRATE-BEGIN: lm-model", trimws(template))
  end <- match("# MIGRATE-END: lm-model", trimws(template))
  region <- template[seq.int(begin + 1L, end - 1L)]
  choice <- function(name) grep(paste0("^", name, " <- "), region)
  response_name <- if (length(choice("TREATMENT"))) "TREATMENT" else "OUTCOME"
  nominal_template <- length(choice("REFERENCE_LEVEL")) > 0L
  ordinal_template <- !nominal_template && !length(choice("EVENT_LEVEL")) && !length(choice("TREATED_LEVEL"))

  walk <- .sas_proc_walk(code, "logistic")
  st <- walk$st
  low <- walk$low
  n <- nrow(st)
  step <- walk$step
  head <- walk$head
  joined <- walk$joined
  logistic <- walk$fits
  starts <- walk$starts
  live <- walk$live
  derived <- walk$derived
  steps <- lapply(starts[live], function(s) {
    at <- which(step == s & !grepl("^(run|quit)$", low))
    .lm_read_step(st$text[at], low[at], derived)
  })

  # The report: the read steps' MODEL and BY lines, the pooling step ignored.
  kind <- rep("other", n)
  kind[logistic] <- "proc"
  kind[logistic & grepl("^(model|by)\\b", low)] <- "model"
  kind[logistic & (grepl("^where\\b", low) | grepl("\\(\\s*where\\s*=", low))] <- "subset"
  kind[step %in% starts[!live]] <- "dormant"
  kind[grepl("^proc\\s+mianalyze\\b", head)] <- "pooling"
  line_kind <- rep("", length(text))
  rank <- c(pooling = 1L, model = 2L, proc = 3L, other = 4L, subset = 5L, dormant = 6L)
  for (i in seq_len(n)) {
    for (l in seq.int(st$first[[i]], st$last[[i]])) {
      if (!nzchar(line_kind[[l]]) || rank[[kind[[i]]]] > rank[[line_kind[[l]]]]) line_kind[[l]] <- kind[[i]]
    }
  }
  listed <- nzchar(trimws(text)) & !withheld & !comment
  pick <- function(k) which(listed & line_kind %in% k)
  ignored <- rbind(row(which(comment), text[comment], "Comment."),
                   row(pick("pooling"), text[pick("pooling")], .lm_reasons[["pooling"]]))
  unresolved <- do.call(rbind, lapply(c("proc", "other", "subset", "dormant"), function(k) {
    row(pick(k), text[pick(k)], .lm_reasons[[k]])
  }))
  result <- function(lines, translated, extra = NULL) {
    unresolved <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = c("lm-model" = paste(lines, collapse = "\n")), translated = translated,
                            unresolved = unresolved[order(unresolved$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  model_rows <- row(pick("model"), text[pick("model")], .lm_reasons[["model"]])
  refuse <- function(reason) {
    result(region, model_rows[0L, ], rbind(
      row(model_rows$line, model_rows$text, "A PROC LOGISTIC MODEL or BY statement; not migrated, see below."),
      row(NA_integer_, "PROC LOGISTIC", paste0(reason, ", so the model choices keep the template's values and their ",
                                               "EDIT: markers."))
    ))
  }
  if (!length(steps)) {
    return(refuse(if (length(starts)) "No PROC LOGISTIC known to run was found" else "No PROC LOGISTIC was found"))
  }
  # A fit the converter cannot see may be the job's final model: a PROC
  # LOGISTIC that may not run, or code a macro call or %INCLUDE brings in.
  if (any(!live)) {
    return(refuse(paste("A PROC LOGISTIC inside a %MACRO definition, a %DO block or after %THEN or %ELSE may be",
                        "the job's model")))
  }
  macros <- regmatches(tolower(joined), gregexpr("%[a-z_][a-z0-9_]*", tolower(joined)))[[1L]]
  if (any(!substring(macros, 2L) %in% .lm_macro_statements)) {
    return(refuse("The job calls a macro or %INCLUDEs code, which may fit a model the converter cannot see"))
  }
  bad <- vapply(steps, `[[`, "", "bad")
  if (any(nzchar(bad))) return(refuse(paste("A PROC LOGISTIC", bad[nzchar(bad)][[1L]])))
  shape <- c("response", "response_options", "effects", "imputation", "nominal", "descending", "inexact", "options",
             "class_vars", "statements")
  if (length(unique(lapply(steps, function(s) s[shape]))) > 1L) {
    return(refuse(paste("The job fits PROC LOGISTIC more than once with different models, and which one this job",
                        "replaces is the author's choice")))
  }
  fit <- steps[[1L]]
  if (fit$nominal != nominal_template) {
    return(refuse(if (fit$nominal) {
      "The PROC LOGISTIC fits a generalized logit (LINK=GLOGIT), which is the nominal template's model, not this one's"
    } else {
      "The PROC LOGISTIC does not fit a generalized logit (LINK=GLOGIT), which the nominal template's model is"
    }))
  }

  set_line <- function(region, name, value, note) {
    region[[grep(paste0("^", name, " <- "), region)]] <- paste0(formatC(paste(name, "<-", value), width = -42L), " # ", note)
    region
  }
  region <- set_line(region, response_name, encodeString(fit$response, quote = '"'), "from the SAS MODEL response.")
  if (nzchar(fit$inexact)) {
    at <- choice("PREDICTORS")
    region <- append(region, paste0("# EDIT: PREDICTORS keeps the template's value: ", fit$inexact, "."), at - 1L)
    unresolved <- rbind(unresolved, row(NA_integer_, "PREDICTORS", paste0(
      "PREDICTORS was not migrated: ", fit$inexact, "."
    )))
  } else {
    predictors <- paste0("c(", paste(encodeString(fit$effects, quote = '"'), collapse = ", "), ")")
    region <- set_line(region, "PREDICTORS", predictors, "from the SAS MODEL statement.")
  }
  imputation <- if (fit$imputation) "\"_imputation_\"" else "NULL"
  source_note <- if (fit$imputation) "from the SAS BY _IMPUTATION_." else "the SAS fit one dataset, with no BY _IMPUTATION_."
  region <- set_line(region, "IMPUTATION", imputation, source_note)
  notes <- c(
    if (nzchar(fit$response_options)) paste0("# The SAS MODEL named its response ", fit$response, "(", fit$response_options, ")."),
    if (fit$descending) "# The SAS PROC LOGISTIC statement gave DESCENDING.",
    if (ordinal_template && !fit$descending) {
      "# SAS's cumulative logit modeled the probability of the lower ordered values unless DESCENDING was given."
    },
    paste("# The levels above are values of the R data, which SAS's formatted values need not match:",
          "check each against the data.")
  )
  region <- c(region, notes)
  tryCatch(parse(text = region), error = function(e) {
    stop("Generated lm-model region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  result(region, model_rows)
}
