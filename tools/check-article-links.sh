#!/usr/bin/env bash
# Fail when a template links an article on the package site that the site does
# not build. A template is copied into a study and rendered for years, so a link
# it carries must name an article that exists and that _pkgdown.yml lists.
# The articles are left out of the package tarball, so this runs on the
# checkout, in lint.yaml, rather than as a test.
#
# Usage: tools/check-article-links.sh   (from the repository root)
#
# It checks the page a link names, not an #anchor within it.

set -uo pipefail
# Links are read from files and split into words below; a * or ? in one must not expand to file names.
set -f

if [ ! -d inst/templates ] || [ ! -f _pkgdown.yml ]; then
  echo "Run this from the repository root: no inst/templates or _pkgdown.yml here."
  exit 2
fi

SITE='ehrlinger\.github\.io/hvtiRtemplates/articles/'
status=0
# Every link into articles/, up to the first character that ends a URL in markdown or HTML, so that a name the
# strict pattern below would not match is reported rather than skipped.
links=$(grep -rhoE "${SITE}[^]()<>\"'[:space:]#]*" inst/templates | sed -E "s#.*/articles/##; s#\.\$##" | sort -u)
names=""
for link in $links; do
  if [[ "$link" =~ ^[A-Za-z0-9_-]+\.html$ ]]; then
    names="$names ${link%.html}"
  else
    echo "A template links articles/${link}, which is not an article page: expected articles/<name>.html."
    status=1
  fi
done
# pkgdown publishes vignettes/articles/<name> and the top-level vignettes/<name> alike at
# articles/<name>.html; _pkgdown.yml lists the first as articles/<name> and the second as <name>.
for name in $names; do
  if [ -f "vignettes/articles/${name}.qmd" ] || [ -f "vignettes/articles/${name}.Rmd" ]; then
    entry="articles/${name}"
  elif [ -f "vignettes/${name}.qmd" ] || [ -f "vignettes/${name}.Rmd" ]; then
    entry="${name}"
  else
    echo "A template links articles/${name}.html, but vignettes/ has no ${name}.qmd or .Rmd."
    status=1
    continue
  fi
  if ! grep -qE "^[[:space:]]*-[[:space:]]*${entry}[[:space:]]*$" _pkgdown.yml; then
    echo "A template links articles/${name}.html, but _pkgdown.yml does not list ${entry}."
    status=1
  fi
done
if [ "$status" -eq 0 ]; then
  echo "Article links: $(echo $names | wc -w | tr -d ' ') articles linked from the templates, all built."
fi
exit "$status"
