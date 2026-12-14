#!/usr/bin/env bash
# Regression check for publish.sh: pack a synthetic gallery, from a folder that
# is not named gallery and whose files carry macOS extended attributes, with gh
# stubbed so nothing is uploaded. Every member of the archive must sit under
# gallery/ (the pkgdown workflow refuses anything else), read with Python's
# tarfile so AppleDouble members that bsdtar's own listing hides are seen.
#   bash dev/gallery/check-publish.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/site/reports"
printf '<html></html>\n' > "$t/site/index.html"
printf 'x\n' > "$t/site/gallery-data.js"
printf '<html></html>\n' > "$t/site/reports/a.html"
if command -v xattr >/dev/null 2>&1; then
  for f in "$t/site" "$t/site/index.html" "$t/site/reports/a.html"; do xattr -w com.example.test 1 "$f"; done
fi
cat > "$t/bin/gh" <<EOF
#!/bin/sh
[ "\$1 \$2" = "release upload" ] && cp "\$4" "$t/got.tar.gz"
exit 0
EOF
chmod +x "$t/bin/gh"
PATH="$t/bin:$PATH" bash "$here/publish.sh" "$t/site" >/dev/null
python3 - "$t/got.tar.gz" <<'PY'
import sys, tarfile
names = tarfile.open(sys.argv[1]).getnames()
bad = [n for n in names if n != "gallery" and not n.startswith("gallery/")]
if bad or "gallery/reports/a.html" not in names:
    sys.exit("publish.sh packed members outside gallery/ or lost a report: %s" % (bad or names))
print("publish.sh: %d members, all under gallery/" % len(names))
PY
