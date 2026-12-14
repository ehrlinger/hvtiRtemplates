# The mm converter. An mm SAS job fits PROC MIXED with a REPEATED or a RANDOM
# statement. It fills, as the lm and rm converters do, only what the SAS states
# exactly: the subject, the response and its scale (through rm's reader), the
# time terms the DATA step makes in one of a few plain forms, the other effects
# when they are an exact list of master columns, each step's covariance
# structure, the visit, the slope and the method. Steps that agree on the mean
# model and differ only in covariance give STRUCTURE in source order. The design
# is in the mm converter spec of 2026-12-03 under dev/specs.

.mm_reasons <- c(
  model = "A PROC MIXED MODEL, REPEATED, RANDOM or BY statement read into the study choices.",
  proc = "Part of the PROC MIXED step; the template fits the model itself.",
  pooling = "Pools across imputations, which the template does not yet.",
  subset = paste(
    "Fits the model to a subset of the rows; the template fits it to the rows DATASET, ANALYSIS_SET and WHERE",
    "choose, so set them to the same subset."
  ),
  dormant = paste(
    "A PROC MIXED inside a %MACRO definition, a %DO block or after %THEN or %ELSE, which may never run,",
    "so it was not read."
  ),
  other = paste(
    "Not translated. A column this job derives must be in the dataset DATASET names, the prediction grid is",
    "PREDICT_AT and PREDICT_TIMES, and a subset belongs in WHERE or an analysis set."
  )
)

# The value of a `name=` option in a statement's text, or NA.
.mm_option <- function(text, name) {
  hit <- regmatches(text, regexec(paste0("\\b(?:", name, ")\\s*=\\s*([a-z_][a-z0-9_*]*(?:\\s*\\([^)]*\\))?)"), text,
                                  perl = TRUE))[[1L]]
  if (length(hit)) gsub("\\s+", "", hit[[2L]]) else NA_character_
}

# One PROC MIXED step as the choices it states. `bad` is a reason nothing in
# the step can migrate; `covariance` is NA with `covariance_why` when its
# structure is one the template does not offer.
.mm_read_step <- function(low, text) {
  # The PROC MIXED options alone: quoted values and parenthesized dataset
  # options, such as DATA=mm(WHERE=(...)), are not options.
  head <- gsub("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", "''", low[[1L]], perl = TRUE)
  while (grepl("\\([^()]*\\)", head)) head <- gsub("\\([^()]*\\)", " ", head)
  out <- list(data = "", class_read = TRUE, response = NA_character_, effects = character(), options = "", class_vars = character(),
              subject = NA_character_, method = "reml", covariance = NA_character_, covariance_why = "",
              effect = NA_character_, bad = "", statements = character(),
              empirical = grepl("\\bempirical\\b", head))
  method <- .mm_option(head, "method")
  if (!is.na(method)) out$method <- method
  # A METHOD= the converter cannot read, such as a macro variable, is not SAS's default.
  given <- regmatches(head, regexec("\\bmethod\\s*=\\s*([^ ]+)", head))[[1L]]
  if (is.na(method) && length(given)) out$method <- given[[2L]]
  # A macro variable among the PROC MIXED options may set METHOD=, even after a stated one.
  if (grepl("&", head, fixed = TRUE)) out$method <- "&"
  # Fits of one model to different datasets are fits to different cohorts.
  # Its options, such as WHERE=, go with it, quoted values in their own case.
  keyed <- .sas_lower_code(text)
  out$data <- regmatches(keyed[[1L]], regexpr("\\bdata\\s*=.*$", keyed[[1L]]))
  models <- which(startsWith(low, "model "))
  if (length(models) != 1L) {
    out$bad <- "has no MODEL statement, or more than one"
    return(out)
  }
  model <- regmatches(low[[models]], regexec("^model\\s+([a-z_][a-z0-9_]*)\\s*=(.*)$", low[[models]]))[[1L]]
  if (!length(model)) {
    out$bad <- "has a MODEL statement the converter cannot read, such as one with several responses"
    return(out)
  }
  others <- low[-c(1L, models)]
  if (any(startsWith(others, "&"))) {
    out$bad <- "has a statement made of a macro variable, which may weight, subset or change the fit"
    return(out)
  }
  # What else the step states, such as WHERE or PARMS, must agree between paired fits.
  keyed_others <- keyed[-c(1L, models)]
  out$statements <- sort(keyed_others[!grepl("^(ods|output|repeated|random|lsmeans|estimate|contrast|title[0-9]*|footnote[0-9]*)\\b",
                                             others)])
  if (any(grepl("^by\\b", others))) {
    out$bad <- if (any(grepl("^by\\b.*\\b_imputation_\\b", others))) {
      "pools imputations (BY _IMPUTATION_), which the template does not yet"
    } else {
      "fits one model per BY group, which the template does not"
    }
    return(out)
  }
  if (any(grepl("^(weight|freq)\\b", others))) {
    out$bad <- "weights its rows (WEIGHT or FREQ), which the template does not"
    return(out)
  }
  out$response <- model[[2L]]
  parts <- regmatches(model[[3L]], regexpr("/", model[[3L]]), invert = TRUE)[[1L]]
  out$effects <- strsplit(trimws(parts[[1L]]), "\\s+")[[1L]]
  out$options <- if (length(parts) > 1L) trimws(parts[[2L]]) else ""
  if (grepl("&", out$options, fixed = TRUE)) {
    out$bad <- "sets its MODEL options through a macro variable, which may drop the intercept (NOINT)"
    return(out)
  }
  if (grepl("\\bnoint\\b", out$options)) {
    out$bad <- "fits no intercept (NOINT), which the template does not"
    return(out)
  }
  # Quoted values go first, so a / or ) inside one cannot cut the list.
  out$class_vars <- sort(unique(unlist(lapply(grep("^class\\b", others, value = TRUE), function(s) {
    s <- gsub("'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"", "''", sub("^class\\b", "", s), perl = TRUE)
    s <- gsub("\\([^)]*\\)", " ", sub("/.*$", "", s))
    strsplit(trimws(s), "\\s+")[[1L]]
  }))))
  # _ALL_, _NUMERIC_ and _CHARACTER_ name lists of columns, not a column.
  out$class_read <- all(grepl("^[a-z_][a-z0-9_]*$", out$class_vars)) &&
    !any(out$class_vars %in% c("_all_", "_numeric_", "_character_"))

  repeated <- grep("^repeated\\b", others, value = TRUE)
  random <- grep("^random\\b", others, value = TRUE)
  unread <- function(why) {
    out$covariance_why <- why
    out
  }
  if (length(repeated) + length(random) == 0L) {
    out$bad <- "has neither a RANDOM nor a REPEATED statement, so it is an ordinary linear model, which is rm's"
    return(out)
  }
  if (length(repeated) + length(random) > 1L) {
    return(unread("states more than one RANDOM or REPEATED statement, which the template does not offer"))
  }
  statement <- c(repeated, random)
  # A macro variable may complete a name (SUBJECT=id&sfx.) or add an effect or option.
  if (grepl("&", statement, fixed = TRUE)) {
    return(unread("names its effects, subject or options through a macro variable, which the converter cannot read"))
  }
  parts <- regmatches(statement, regexpr("/", statement), invert = TRUE)[[1L]]
  if (length(parts) < 2L) return(unread("names no subject (SUBJECT=)"))
  effects <- strsplit(trimws(sub("^(repeated|random)\\b", "", parts[[1L]])), "\\s+")[[1L]]
  effects <- effects[nzchar(effects)]
  out$subject <- .mm_option(parts[[2L]], "subject|sub")
  type <- .mm_option(parts[[2L]], "type")
  if (is.na(type) && grepl("\\btype\\s*=", parts[[2L]])) {
    return(unread("sets TYPE= in a form the converter cannot read, such as a macro variable"))
  }
  if (is.na(out$subject) || grepl("[(*]", out$subject)) {
    out$subject <- NA_character_
    return(unread("names no plain subject column (SUBJECT=)"))
  }
  if (grepl("\\b(group|grp)\\s*=", parts[[2L]])) {
    return(unread("fits a covariance per group (GROUP=), which the template does not offer"))
  }
  if (any(grepl("^parms\\b", others)) || grepl("\\b(nobound|noprofile)\\b", head)) {
    return(unread("sets or constrains the covariance parameters (PARMS, NOBOUND or NOPROFILE), which the template does not"))
  }
  if (length(repeated)) {
    if (grepl("\\blocal\\b", parts[[2L]])) return(unread("adds a residual variance (LOCAL), which the template does not"))
    covariance <- c(cs = "cs", "ar(1)" = "ar1", un = "un")[type]
    if (is.na(covariance)) {
      return(unread(paste0("fits TYPE=", if (is.na(type)) "VC, SAS's default," else toupper(type),
                           " in REPEATED, which the template does not offer")))
    }
    if (covariance != "cs") {
      if (length(effects) != 1L) return(unread("fits AR(1) or UN with no single REPEATED effect"))
      out$effect <- effects[[1L]]
    }
    out$covariance <- unname(covariance)
    return(out)
  }
  if (!is.na(type) && type != "vc") {
    return(unread(paste0("fits TYPE=", toupper(type), " in RANDOM, which the template does not offer")))
  }
  if (!length(effects) || !effects[[1L]] %in% c("int", "intercept") || length(effects) > 2L) {
    return(unread("has a RANDOM statement other than an intercept, or an intercept and one slope"))
  }
  if (length(effects) == 2L && effects[[2L]] %in% out$class_vars) {
    return(unread("has a RANDOM effect in a CLASS statement, one random effect per level, not a slope"))
  }
  if (length(effects) == 2L) {
    out$effect <- effects[[2L]]
    out$covariance <- "slope"
  } else {
    out$covariance <- "random"
  }
  out
}

# The R term for a MODEL effect one DATA-step assignment makes from a single
# column: list(source, term), or NULL when the form is not one the converter
# reads. `statement` is the assignment, lowercase.
.mm_time_term <- function(effect, statement) {
  rhs <- gsub("\\s+", "", sub(paste0("^", effect, "\\s*=\\s*"), "", statement))
  if (identical(rhs, statement) || !nzchar(rhs)) return(NULL)
  col <- "([a-z_][a-z0-9_]*)"
  num <- "([0-9]+(?:\\.[0-9]+)?|\\.[0-9]+)"
  forms <- list(
    list(paste0("^1/\\(", col, "\\+", num, "\\)$"), function(m) c(m[[2L]], sprintf("I(1/(%s + %s))", m[[2L]], m[[3L]]))),
    list(paste0("^1/\\(", num, "\\+", col, "\\)$"), function(m) c(m[[3L]], sprintf("I(1/(%s + %s))", m[[3L]], m[[2L]]))),
    list(paste0("^1/", col, "$"), function(m) c(m[[2L]], sprintf("I(1/%s)", m[[2L]]))),
    list(paste0("^log\\(", col, "\\+", num, "\\)$"), function(m) c(m[[2L]], sprintf("log(%s + %s)", m[[2L]], m[[3L]]))),
    list(paste0("^log\\(", num, "\\+", col, "\\)$"), function(m) c(m[[3L]], sprintf("log(%s + %s)", m[[3L]], m[[2L]]))),
    list(paste0("^log\\(", col, "\\)$"), function(m) c(m[[2L]], sprintf("log(%s)", m[[2L]]))),
    list(paste0("^", col, "\\*", col, "$"), function(m) if (m[[2L]] == m[[3L]]) c(m[[2L]], sprintf("I(%s^2)", m[[2L]]))),
    list(paste0("^", col, "\\*\\*([0-9]+)$"), function(m) c(m[[2L]], sprintf("I(%s^%s)", m[[2L]], m[[3L]]))),
    list(paste0("^sqrt\\(", col, "\\)$"), function(m) c(m[[2L]], sprintf("sqrt(%s)", m[[2L]])))
  )
  for (form in forms) {
    m <- regmatches(rhs, regexec(form[[1L]], rhs, perl = TRUE))[[1L]]
    if (length(m)) {
      hit <- form[[2L]](m)
      # A function's name is not a column.
      if (length(hit) && !hit[[1L]] %in% c("log", "sqrt")) return(list(source = hit[[1L]], term = hit[[2L]]))
    }
  }
  NULL
}

# The time and the other effects of the MODEL: list(time, terms, predictors,
# term_of), or a string saying why they cannot be told apart, from the
# statements before the fit. An assignment inside a DO block, a %MACRO
# definition, a %DO block or after %THEN or %ELSE is not a plain one.
.mm_time <- function(effects, walk, before, data) {
  writes <- walk$writes[seq_len(before)]
  low <- walk$low[seq_len(before)]
  derived <- unlist(writes)
  if ("*" %in% derived) {
    return("a DATA step reads another dataset, renames or writes through an array, so a column may not be the master's")
  }
  made <- lapply(effects, function(e) {
    at <- which(vapply(writes, function(w) e %in% w, logical(1L)))
    if (!length(at)) return("plain")
    if (length(at) > 1L) return(NULL)
    if (!.sas_plain_write(walk, at, before, data)) {
      return(NULL)
    }
    .mm_time_term(e, low[[at]])
  })
  if (any(vapply(made, is.null, logical(1L)))) {
    return("a MODEL effect is made by a DATA step in a form other than the time transforms the converter reads")
  }
  terms <- !vapply(made, identical, logical(1L), "plain")
  sources <- unique(vapply(made[terms], `[[`, "", "source"))
  if (!length(sources)) return("no MODEL effect is a time transform the DATA step makes, so the time terms are not stated")
  if (length(sources) > 1L) return(paste0("the time transforms read more than one column (", paste(sources, collapse = ", "), ")"))
  if (sources %in% derived) return(paste0("the time column ", sources, " is itself made by a DATA step"))
  is_time <- terms | effects == sources
  term_of <- ifelse(terms, vapply(made, function(m) if (is.list(m)) m$term else "", ""), effects)
  list(time = sources, terms = term_of[is_time], predictors = effects[!is_time],
       term_of = stats::setNames(term_of[is_time], effects[is_time]))
}

# Whether the column the time transforms read is the fit's time: every effect
# a REPEATED or RANDOM statement names is that column or one of its terms, and
# when none is named the column is itself a MODEL effect.
.mm_time_tied <- function(time, steps, effects) {
  named <- unique(stats::na.omit(vapply(steps, `[[`, "", "effect")))
  if (length(named)) return(all(named == time$time | named %in% names(time$term_of)))
  time$time %in% effects
}

.migrate_mm <- function(evidence, template) {
  row <- function(line, text, reason) data.frame(line = as.integer(line), text = text, reason = rep(reason, length(line)))
  inline <- .sas_inline_data(evidence$source)
  code <- .sas_mask_comments(inline$source$text)
  text <- sub("\\s+$", "", .sas_mask_literals(code))
  withheld <- seq_along(text) %in% inline$withheld$line
  comment <- nzchar(trimws(evidence$source$text)) & !nzchar(trimws(text)) & !withheld
  text[comment] <- "[comment]"
  begin <- match("# MIGRATE-BEGIN: mm-model", trimws(template))
  end <- match("# MIGRATE-END: mm-model", trimws(template))
  region <- template[seq.int(begin + 1L, end - 1L)]

  walk <- .sas_proc_walk(code, "mixed")
  low <- walk$low
  starts <- walk$starts
  steps <- lapply(starts[walk$live], function(s) {
    at <- walk$step == s & !grepl("^(run|quit)$", low)
    .mm_read_step(low[at], walk$st$text[at])
  })

  line_kind <- .sas_fit_lines(walk, length(text), "^(model|by|repeated|random)\\b")
  listed <- nzchar(trimws(text)) & !withheld & !comment
  pick <- function(k) which(listed & line_kind %in% k)
  ignored <- rbind(row(which(comment), text[comment], "Comment."),
                   row(pick("pooling"), text[pick("pooling")], .mm_reasons[["pooling"]]))
  unresolved <- do.call(rbind, lapply(c("proc", "other", "subset", "dormant"), function(k) {
    row(pick(k), text[pick(k)], .mm_reasons[[k]])
  }))
  result <- function(lines, translated, extra = NULL) {
    unresolved <- rbind(unresolved, extra)
    .sas_inline_result(list(regions = c("mm-model" = paste(lines, collapse = "\n")), translated = translated,
                            unresolved = unresolved[order(unresolved$line), ], ignored = ignored[order(ignored$line), ]),
                       inline)
  }
  model_rows <- row(pick("model"), text[pick("model")], .mm_reasons[["model"]])
  refuse <- function(reason) {
    result(region, model_rows[0L, ], rbind(
      row(model_rows$line, model_rows$text, "A PROC MIXED statement; not migrated, see below."),
      row(NA_integer_, "PROC MIXED", paste0(reason, ", so the model choices keep the template's values and their ",
                                            "EDIT: markers."))
    ))
  }
  if (!length(steps)) {
    return(refuse(if (length(starts)) "No PROC MIXED known to run was found" else "No PROC MIXED was found"))
  }
  if (any(!walk$live)) {
    return(refuse(paste("A PROC MIXED inside a %MACRO definition, a %DO block or after %THEN or %ELSE may be",
                        "the job's model")))
  }
  macros <- regmatches(tolower(walk$joined), gregexpr("%[a-z_][a-z0-9_]*", tolower(walk$joined)))[[1L]]
  if (any(!substring(macros, 2L) %in% .lm_macro_statements)) {
    return(refuse("The job calls a macro or %INCLUDEs code, which may fit a model the converter cannot see"))
  }
  bad <- vapply(steps, `[[`, "", "bad")
  if (any(nzchar(bad))) return(refuse(paste("A PROC MIXED", bad[nzchar(bad)][[1L]])))
  shape <- c("data", "response", "effects", "options", "class_vars", "subject", "method", "statements")
  if (length(unique(lapply(steps, function(s) s[shape]))) > 1L) {
    return(refuse(paste("The job fits PROC MIXED more than once with different mean models or datasets, and which one",
                        "this job replaces is the author's choice")))
  }
  apart <- .sas_fits_apart(walk)
  if (nzchar(apart)) return(refuse(apart))
  fit <- steps[[1L]]
  # Each choice held for review gets a marker in the region and a row in the report.
  held <- character()
  confirm_time <- NULL
  q <- function(x) encodeString(x, quote = '"')
  vec <- function(x) if (length(x) == 1L) q(x) else paste0("c(", paste(q(x), collapse = ", "), ")")

  # Only a step that runs before the first fit can make what the fits model.
  before <- seq_len(min(starts) - 1L)
  writes <- walk$writes[before]
  derived <- unlist(writes)

  if (!is.na(fit$subject) && !fit$subject %in% fit$class_vars) {
    held[["ID"]] <- "the SAS SUBJECT= is not in a CLASS statement, so SAS read a new subject wherever its value changed"
    region <- .region_hold(region, "ID", held[["ID"]])
  } else if (!is.na(fit$subject) && !"*" %in% derived && !fit$subject %in% derived) {
    region <- .region_set(region, "ID", q(fit$subject), "from the SAS SUBJECT=.")
  } else {
    held[["ID"]] <- "the SAS SUBJECT= is missing, or a column a DATA step of this job may make"
    region <- .region_hold(region, "ID", held[["ID"]])
  }

  response <- .rm_response(fit$response, walk, min(starts) - 1L, fit$data)
  if (is.character(response)) {
    held[["OUTCOME"]] <- response
    region <- .region_hold(region, "OUTCOME", held[["OUTCOME"]])
  } else {
    region <- .region_set(region, "OUTCOME", q(response$outcome), if (response$scale == "log") {
      paste0("the SAS MODEL response ", fit$response, ", log() of this.")
    } else {
      "from the SAS MODEL response."
    })
    region <- .region_set(region, "RESPONSE_SCALE", q(response$scale), if (response$scale == "log") {
      paste0("the SAS DATA step made ", fit$response, " as log().")
    } else {
      "the SAS modeled the response as it was read."
    })
  }

  time <- .mm_time(fit$effects, walk, min(starts) - 1L, fit$data)
  plain <- grepl("^[a-z][a-z0-9_]*$", fit$effects) & make.names(fit$effects) == fit$effects
  if (!all(plain)) {
    time <- "a MODEL effect is not a plain column name: an interaction, a nested effect or a macro variable"
  } else if (!fit$class_read) {
    time <- paste("a CLASS statement names its variables through a macro variable or a list such as _ALL_, so which",
                  "effects SAS fits as categories is not stated")
  } else if (!is.character(time) && !.mm_time_tied(time, steps, fit$effects)) {
    time <- paste("the column the time transforms read is not the time the fit names (the REPEATED effect or the RANDOM",
                  "slope), nor itself a MODEL effect, so it may be a covariate")
  } else if (!is.character(time) && any(names(time$term_of) %in% fit$class_vars)) {
    time <- "a time effect is in a CLASS statement, which SAS fits as one mean per level and R would fit as a number"
  }
  if (is.character(time)) {
    held[["TIME"]] <- time
    region <- .region_hold(region, "TIME", held[["TIME"]])
    held[["TIME_TERMS"]] <- time
    region <- .region_hold(region, "TIME_TERMS", held[["TIME_TERMS"]])
    held[["PREDICTORS"]] <- "the time terms could not be told from the covariates"
    region <- .region_hold(region, "PREDICTORS", held[["PREDICTORS"]])
  } else {
    region <- .region_set(region, "TIME", q(time$time), "the column the SAS DATA step made the time terms from.")
    region <- .region_set(region, "TIME_TERMS", paste0("c(", paste(q(time$terms), collapse = ", "), ")"),
                          "from the SAS DATA step's time transforms.")
    inexact <- if (any(time$predictors %in% fit$class_vars)) {
      "a covariate is in a CLASS statement, which SAS reads as categories and R reads as numbers unless it is a factor"
    } else if (any(time$predictors %in% derived)) {
      "a covariate is derived by a DATA step of this job, so the master's column is not the one modeled"
    } else {
      ""
    }
    if (nzchar(inexact)) {
      held[["PREDICTORS"]] <- inexact
      region <- .region_hold(region, "PREDICTORS", held[["PREDICTORS"]])
    } else {
      predictors <- if (length(time$predictors)) vec(time$predictors) else "character()"
      region <- .region_set(region, "PREDICTORS", predictors, "from the SAS MODEL statement.")
    }
    # With no AR(1) or UN REPEATED effect and no RANDOM slope, TIME is tied to the fit only as a MODEL effect,
    # which a covariate entered both raw and transformed also is. TIME_TERMS and the covariates in PREDICTORS
    # come from the same reading, so each filled one stays filled and the author confirms it. The lines go in
    # after every .region_set, which strips EDIT: from the comments above the line it sets.
    if (!length(stats::na.omit(vapply(steps, `[[`, "", "effect")))) {
      confirm_time <- paste("the fit names no AR(1) or UN REPEATED effect and no RANDOM slope, so TIME was read as the",
                            "MODEL effect the time transforms come from, which a covariate entered both raw and",
                            "transformed also is")
      for (name in setdiff(c("TIME", "TIME_TERMS", "PREDICTORS"), names(held))) {
        at <- grep(paste0("^", name, " <- "), region)[[1L]]
        region <- append(region, paste0("# EDIT: confirm ", name, " follows from TIME being the time: ", confirm_time, "."),
                         at - 1L)
      }
    }
  }

  covariance <- vapply(steps, `[[`, "", "covariance")
  why <- vapply(steps, `[[`, "", "covariance_why")
  structures <- unique(covariance)
  if (anyNA(covariance)) {
    held[["STRUCTURE"]] <- paste("a PROC MIXED", why[nzchar(why)][[1L]])
    region <- .region_hold(region, "STRUCTURE", held[["STRUCTURE"]])
  } else {
    region <- .region_set(region, "STRUCTURE", vec(structures), if (length(structures) > 1L) {
      "the SAS fits, in source order; the first is reported."
    } else {
      "from the SAS REPEATED or RANDOM statement."
    })
  }
  effect_of <- function(kind) unique(stats::na.omit(vapply(steps[covariance %in% kind], `[[`, "", "effect")))
  visits <- effect_of(c("ar1", "un"))
  if (!length(visits)) {
    region <- .region_set(region, "VISIT", "NULL", "no AR(1) or UN structure uses it.")
  } else if (!is.character(time) && identical(visits, time$time)) {
    region <- .region_set(region, "VISIT", "NULL", "SAS ranked the levels of the REPEATED effect, TIME, as NULL does.")
  } else {
    held[["VISIT"]] <- paste0("the SAS REPEATED effect is ", paste(.sas_mask_literals(visits), collapse = ", "),
                              ", not TIME's column, and a ",
                              "named VISIT keeps a schedule's gaps where SAS closed them")
    region <- .region_hold(region, "VISIT", held[["VISIT"]])
  }
  slopes <- effect_of("slope")
  if (!length(slopes)) {
    region <- .region_set(region, "SLOPE", "NULL", "no \"slope\" structure uses it.")
  } else if (length(slopes) == 1L && !is.character(time) && slopes %in% names(time$term_of)) {
    region <- .region_set(region, "SLOPE", q(time$term_of[[slopes]]), paste0("the SAS RANDOM int ", slopes, "."))
  } else {
    held[["SLOPE"]] <- paste0("the SAS RANDOM slope is on ", paste(.sas_mask_literals(slopes), collapse = ", "),
                              ", which is not one time term read")
    region <- .region_hold(region, "SLOPE", held[["SLOPE"]])
  }
  method <- c(reml = "REML", ml = "ML")[fit$method]
  if (is.na(method)) {
    held[["METHOD"]] <- if (grepl("&", fit$method, fixed = TRUE)) {
      "the SAS may set METHOD= through a macro variable"
    } else {
      paste0("the SAS fit METHOD=", toupper(.sas_mask_literals(fit$method)), ", which the template does not offer")
    }
    region <- .region_hold(region, "METHOD", held[["METHOD"]])
  } else {
    note <- if (fit$method == "reml") "SAS's METHOD, stated or by default." else "the SAS METHOD=ML."
    region <- .region_set(region, "METHOD", q(unname(method)), note)
  }
  region <- .region_set(region, "IMPUTATION", "NULL", "the SAS fit one dataset, with no BY _IMPUTATION_.")
  options <- strsplit(trimws(gsub("\\s*=\\s*", "=", fit$options)), "\\s+")[[1L]]
  options <- options[nzchar(options) & !sub("=.*$", "", options) %in% c("solution", "s", "cl")]
  if (fit$empirical) options <- c(options, "(PROC MIXED) empirical")
  if (length(options)) {
    unresolved <- rbind(unresolved, row(NA_integer_, "MODEL options", paste0(
      "The MODEL options ", toupper(paste(.sas_mask_literals(options), collapse = " ")), " were not translated; the template's ",
      "inference may differ from the SAS output."
    )))
  }
  unresolved <- rbind(unresolved, row(rep(NA_integer_, length(held)), names(held),
                                      paste0(names(held), " was not migrated: ", held, ".")))
  if (!is.null(confirm_time)) {
    confirm <- setdiff(c("TIME", "TIME_TERMS", "PREDICTORS"), names(held))
    unresolved <- rbind(unresolved, row(rep(NA_integer_, length(confirm)), confirm,
                                        paste0(confirm, " was migrated and needs confirming: ", confirm_time, ".")))
  }
  tryCatch(parse(text = region), error = function(e) {
    stop("Generated mm-model region is not valid R: ", conditionMessage(e), call. = FALSE)
  })
  result(region, model_rows)
}
