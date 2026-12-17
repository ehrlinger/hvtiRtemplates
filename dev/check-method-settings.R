# Checks vignettes/articles/method-settings.R, the reader that builds the method articles' settings tables from the
# templates' EDIT: comments. It lives under vignettes/articles, which .Rbuildignore leaves out of the tarball, so
# tests/testthat cannot reach it under R CMD check; this runs on the checkout instead, from lint.yaml.
# Run from the repository root: Rscript dev/check-method-settings.R
owd <- setwd("vignettes/articles")
on.exit(setwd(owd))
source("method-settings.R")
failed <- 0L
check <- function(ok, what) {
  if (!isTRUE(ok)) {
    failed <<- failed + 1L
    cat("FAIL:", what, "\n")
  }
}

# The escaping: < and > outside a code span become entities, inside one they stay, and an unpaired backtick
# neither breaks the cell nor loses a character.
esc <- method_settings_escape
check(identical(esc("column G<K>."), "column G&lt;K&gt;."), "escapes < and > in prose")
check(identical(esc("set `x <- 1` and a > b"), "set `x <- 1` and a &gt; b"), "leaves a code span alone")
check(identical(esc("`<a>`"), "`<a>`"), "a cell that is all code span")
check(identical(esc("a < b `c<d"), "a &lt; b `c<d"), "an unpaired backtick leaves the rest as written")
check(identical(esc("ends in code `x<y`"), "ends in code `x<y`"), "keeps a closing backtick at the end")
check(identical(esc("no markup"), "no markup"), "plain text unchanged")

# Every table an article draws builds, and no About cell carries a raw < outside a code span.
calls <- unlist(lapply(Sys.glob("method-*.qmd"), function(f) {
  regmatches(readLines(f), regexpr('method_settings\\("[a-z]+", ("[A-Za-z0-9_]+"|NULL)\\)', readLines(f)))
}))
for (cl in unique(calls)) {
  tbl <- tryCatch(eval(parse(text = cl)), error = function(e) conditionMessage(e))
  if (is.character(tbl)) {
    check(FALSE, paste(cl, "errors:", tbl))
    next
  }
  prose <- vapply(strsplit(tbl$About, "`", fixed = TRUE), function(p) paste(p[seq_along(p) %% 2L == 1L], collapse = ""),
                  character(1L))
  check(!any(grepl("<", prose, fixed = TRUE)), paste(cl, "has a raw < in an About cell"))
}

# Regression for #875: an EDIT: comment whose example sat on the next line, after a sentence with no colon, ran the
# example's code into the description.
sid <- method_settings("sid", "clusters")
check(!any(grepl("<-|&lt;-", sid$About[grepl("OVERRIDES|COLLAPSE|ORDER_BY", sid$Setting)])),
      "sid-clusters: an example's code runs into a description")

cat(length(unique(calls)), "tables checked,", failed, "failures\n")
if (failed > 0L) quit(status = 1L)
