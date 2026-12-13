#!/bin/sh
# Fail unless the vX.Y.Z tag matches the version in lua/rex-navigator/init.lua
# and CHANGELOG.md has a section for it: scripts/check-version.sh v0.1.0
set -eu
tag=$1
version=$(sed -n "s/^local M = { version = '\(.*\)' }$/\1/p" lua/rex-navigator/init.lua)
if [ "v$version" != "$tag" ]; then
  echo "lua/rex-navigator/init.lua says $version but the tag is $tag" >&2
  exit 1
fi
if [ -z "$(sh scripts/changelog-section.sh "$version")" ]; then
  echo "CHANGELOG.md has no section for $version" >&2
  exit 1
fi
