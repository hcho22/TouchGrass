#!/bin/bash
# Checks what a built Touch Grass .app contains for the configuration it was built with (M6-T5, M6-T7):
#   appstore  a Release build, for the App Store: no beta measures screen (OQ-31) and no debug tools
#   beta      a Beta build, for TestFlight: the beta measures screen, and still no debug tools
#   debug     a Debug build: the beta measures screen and the debug tools
# Each flavour also checks the opposite, so a check that cannot see the markers fails instead of passing by accident.
#
# Usage: scripts/check-build-flavour.sh path/to/TouchGrass.app appstore|beta|debug
set -euo pipefail

app="${1:?usage: $0 path/to/TouchGrass.app appstore|beta|debug}"
flavour="${2:?usage: $0 path/to/TouchGrass.app appstore|beta|debug}"
failures=0

fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

[ -f "$app/TouchGrass" ] || { echo "no TouchGrass binary in $app" >&2; exit 2; }
binaries=("$app/TouchGrass")
[ -f "$app/TouchGrass.debug.dylib" ] && binaries+=("$app/TouchGrass.debug.dylib")

# Whether any of the app's binaries holds `marker`: a Swift type name, which stays in the type metadata of a stripped
# build, or a string literal such as a catalog key the code looks up.
contains() {
  local binary
  for binary in "${binaries[@]}"; do
    if LC_ALL=C grep -a -F -q -- "$1" "$binary"; then return 0; fi
  done
  return 1
}

# The beta measures screen: its view, and the catalog keys of its copy and its shared summary.
beta_markers=(BetaMeasuresView beta.summary.title beta.share.button beta.settings.row)
# The debug tools: launch arguments, the fake iCloud, and the Field log.
debug_markers=(DebugOptions TGMotionScript FakeCloudServer FieldLogView TGSeedProgress)

expect_present() {
  local what="$1"; shift
  for marker in "$@"; do
    contains "$marker" || fail "$what missing: $marker not found"
  done
}

expect_absent() {
  local what="$1"; shift
  for marker in "$@"; do
    if contains "$marker"; then fail "$what present: found $marker"; fi
  done
}

case "$flavour" in
  appstore)
    expect_absent "beta measures screen" "${beta_markers[@]}"
    expect_absent "debug tools" "${debug_markers[@]}"
    ;;
  beta)
    expect_present "beta measures screen" "${beta_markers[@]}"
    expect_absent "debug tools" "${debug_markers[@]}"
    ;;
  debug)
    expect_present "beta measures screen" "${beta_markers[@]}"
    expect_present "debug tools" "${debug_markers[@]}"
    ;;
  *)
    echo "unknown flavour $flavour: use appstore, beta, or debug" >&2
    exit 2
    ;;
esac

if [ "$failures" -gt 0 ]; then
  echo "$failures build flavour check(s) failed for $flavour" >&2
  exit 1
fi
echo "Build flavour OK ($flavour): $app"
