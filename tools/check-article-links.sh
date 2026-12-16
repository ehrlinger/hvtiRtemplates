#!/usr/bin/env bash
# Fail when a template links an article on the package site that the site does
# not build. A template is copied into a study and rendered for years, so a link
# it carries must name an article that exists and that _pkgdown.yml lists.
# The articles are left out of the package tarball, so this runs on the
# checkout, in lint.yaml, rather than as a test.
#
# Usage: tools/check-article-links.sh   (from the repository root)

set -u

SITE='ehrlinger\.github\.io/hvtiRtemplates/articles/'
status=0
names=$(grep -rhoE "${SITE}[A-Za-z0-9_-]+\.html" inst/templates | sed -E "s#.*/articles/##; s#\.html\$##" | sort -u)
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
  echo "Article links: $(echo "$names" | grep -c .) linked, all built."
fi
exit "$status"
