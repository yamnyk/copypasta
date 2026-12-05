#!/usr/bin/env bash
# Tests for scripts/next-version.sh. Run: scripts/test/test-next-version.sh
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
script="$here/../next-version.sh"
fail=0

expect() { # expect <description> <expected> <args...>
  local desc="$1" want="$2"; shift 2
  local got; got="$("$script" "$@" 2>/dev/null)"; local code=$?
  if [[ "$want" == "ERR" ]]; then
    if [[ $code -eq 0 ]]; then echo "FAIL: $desc (expected error, got '$got')"; fail=1; else echo "ok:   $desc"; fi
  elif [[ "$got" != "$want" || $code -ne 0 ]]; then
    echo "FAIL: $desc (want '$want', got '$got', exit $code)"; fail=1
  else
    echo "ok:   $desc"
  fi
}

expect "seed tag with minor gives 0.1.0"  0.1.0 v0.0.0 minor
expect "seed tag with major gives 0.1.0"  0.1.0 v0.0.0 major
expect "seed tag with patch gives 0.1.0"  0.1.0 v0.0.0 patch
expect "patch bump"                       0.1.1 v0.1.0 patch
expect "minor bump resets patch"          0.2.0 v0.1.7 minor
expect "major bump resets minor, patch"   1.0.0 v0.9.3 major
expect "tag without v prefix"             1.2.4 1.2.3 patch
expect "multi-digit parts"                10.20.31 v10.20.30 patch
expect "unknown label fails"              ERR v1.0.0 feature
expect "malformed tag fails"              ERR v1.0 patch
expect "missing args fail"                ERR v1.0.0

exit $fail
