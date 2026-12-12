#!/usr/bin/env bash
set -euo pipefail

# CRAN's signed Intel release. setup-r subsequently configures the R library.
version=4.6.2
installer="$RUNNER_TEMP/R-${version}-x86_64.pkg"
curl --fail --location --silent --show-error --retry 2 --max-time 180 \
  "https://cran.r-project.org/bin/macosx/big-sur-x86_64/base/R-${version}-x86_64.pkg" \
  --output "$installer"
printf '%s  %s\n' a93eca903bb78fcfe67d851e24e0b83e54112db0 "$installer" | shasum -a 1 -c -
pkgutil --check-signature "$installer"
sudo installer -pkg "$installer" -target /

r_bin=/Library/Frameworks/R.framework/Resources/bin
"$r_bin/Rscript" --vanilla -e \
  "stopifnot(R.version[['arch']] == 'x86_64', getRversion() == '$version'); print(R.version)"
printf '%s\n' "$r_bin" >> "$GITHUB_PATH"
printf 'version=%s\n' "$version" >> "$GITHUB_OUTPUT"
