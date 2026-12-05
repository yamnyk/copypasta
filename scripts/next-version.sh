#!/usr/bin/env bash
# Prints the next semver for a release.
# Usage: next-version.sh <last-tag> <label>
#   last-tag: the latest release tag, e.g. v1.4.2 (the seed tag is v0.0.0)
#   label:    major | minor | patch (the label on the dev -> main PR)
# The first release after the v0.0.0 seed is always 0.1.0, whatever the label.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <last-tag> <major|minor|patch>" >&2
  exit 2
fi

tag="${1#v}"
label="$2"

if [[ ! "$tag" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "error: '$1' is not a vMAJOR.MINOR.PATCH tag" >&2
  exit 2
fi
major="${BASH_REMATCH[1]}"; minor="${BASH_REMATCH[2]}"; patch="${BASH_REMATCH[3]}"

case "$label" in
  major|minor|patch) ;;
  *) echo "error: label must be major, minor or patch, got '$label'" >&2; exit 2 ;;
esac

if [[ "$major.$minor.$patch" == "0.0.0" ]]; then
  echo "0.1.0"
  exit 0
fi

case "$label" in
  major) echo "$((major + 1)).0.0" ;;
  minor) echo "$major.$((minor + 1)).0" ;;
  patch) echo "$major.$minor.$((patch + 1))" ;;
esac
