* A new article, *Random hazard forests: what rhf-fit and rhf-explain do*, steps through the time grid, the right-end
  rule and the observed-against-expected check on a worked example, says what each section of both reports answers
  and the order to read them in, and lists every study choice with its default, read from the templates when the site
  is built. `rhf-fit` and `rhf-explain` link it from their opening section, and `tools/check-article-links.sh`, run in
  `lint.yaml`, fails a template linking an article the site does not build.
