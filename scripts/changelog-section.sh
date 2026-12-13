#!/bin/sh
# Print the CHANGELOG.md section for one version (without its heading), for
# use as release notes: scripts/changelog-section.sh 0.1.0
set -eu
version=$1
awk -v v="$version" '
  /^\[[^]]*\]: / { if (found) exit }
  /^## \[/ { if (found) exit; if (index($0, "## [" v "]") == 1) { found = 1; next } }
  found { print }
' CHANGELOG.md | sed -e '/./,$!d'
