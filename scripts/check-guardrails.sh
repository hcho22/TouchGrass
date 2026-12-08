#!/bin/bash
# Checks a built Touch Grass .app against the platform guardrails of the v1 PRD:
#   PLAT-04  no location usage description and no location framework linked
#   PLAT-03  no Apple Health or Apple Watch framework linked
#   PLAT-05  nothing linked from outside the OS (no third-party SDK)
#   BATT-01  no background modes
#   DATA-01  entitlements limited to CloudKit in the private database (no iCloud Drive, no key-value store)
# The unit test GuardrailTests checks the same things inside the Debug test host; this script covers any
# build, including Release and archives.
#
# Usage: scripts/check-guardrails.sh path/to/TouchGrass.app
set -euo pipefail

app="${1:?usage: $0 path/to/TouchGrass.app}"
plist="$app/Info.plist"
failures=0

fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

[ -f "$plist" ] || { echo "no Info.plist in $app" >&2; exit 2; }

keys=$(plutil -convert json -o - "$plist" | python3 -c 'import json,sys; print("\n".join(json.load(sys.stdin).keys()))')
if echo "$keys" | grep -q '^NSLocation'; then
  fail "Info.plist has a location usage description: $(echo "$keys" | grep '^NSLocation' | tr '\n' ' ')"
fi
if echo "$keys" | grep -qx 'UIBackgroundModes'; then
  fail "Info.plist declares background modes"
fi

# Entitlements: only signing basics and CloudKit. An unsigned or simulator build may have none, which passes:
# Apple silicon ad-hoc signs every build, but an Intel Mac leaves a CODE_SIGNING_ALLOWED=NO build unsigned.
signature=$(codesign -d "$app" 2>&1 || true)
if [[ "$signature" == *"not signed at all"* ]]; then
  entitlements=""
elif ! entitlements=$(codesign -d --entitlements :- "$app" 2>/dev/null); then
  fail "could not read entitlements"
  entitlements=""
fi
entitlement_problems=$(printf '%s' "$entitlements" | python3 -c '
import plistlib, sys
data = sys.stdin.buffer.read()
entitlements = plistlib.loads(data) if data.strip() else {}
allowed = {
    "application-identifier", "com.apple.developer.team-identifier", "get-task-allow", "keychain-access-groups",
    "beta-reports-active", "aps-environment", "com.apple.developer.icloud-container-identifiers",
    "com.apple.developer.icloud-container-environment", "com.apple.developer.icloud-services",
}
for key in sorted(set(entitlements) - allowed):
    print("unexpected entitlement " + key)
services = entitlements.get("com.apple.developer.icloud-services", [])
if services not in ([], ["CloudKit"]):
    print("iCloud services other than CloudKit: " + ", ".join(services))
' || echo "could not read entitlements")
if [ -n "$entitlement_problems" ]; then
  while IFS= read -r problem; do fail "$problem"; done <<< "$entitlement_problems"
fi

binaries=("$app/TouchGrass")
[ -f "$app/TouchGrass.debug.dylib" ] && binaries+=("$app/TouchGrass.debug.dylib")

for binary in "${binaries[@]}"; do
  # Every architecture slice of a universal binary, whatever the host; otool prints one unindented
  # "path (architecture ...):" header per slice, and only the indented lines under them are libraries.
  libraries=$(otool -arch all -L "$binary" | grep '^[[:space:]]' | awk '{print $1}' | sort -u)
  for framework in CoreLocation CoreLocationUI MapKit HealthKit WatchConnectivity WeatherKit; do
    if echo "$libraries" | grep -q "/$framework.framework/"; then
      fail "$(basename "$binary") links $framework"
    fi
  done
  outside=$(echo "$libraries" | grep -v -e '^/System/Library/' -e '^/usr/lib/' -e '^@rpath/TouchGrass.debug.dylib$' || true)
  if [ -n "$outside" ]; then
    fail "$(basename "$binary") links libraries from outside the OS: $(echo "$outside" | tr '\n' ' ')"
  fi
done

if [ -d "$app/Frameworks" ]; then
  # Xcode embeds its own test frameworks into a build made for testing; nothing else may be embedded.
  embedded=$(find "$app/Frameworks" -mindepth 1 -maxdepth 1 -exec basename {} \; \
    | grep -v -E '^(libXCTest.*\.dylib|XC[A-Za-z]*\.framework|Testing\.framework)$' || true)
  if [ -n "$embedded" ]; then
    fail "the app embeds frameworks: $(echo "$embedded" | tr '\n' ' ')"
  fi
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures guardrail check(s) failed" >&2
  exit 1
fi
echo "Guardrails OK: $app"
