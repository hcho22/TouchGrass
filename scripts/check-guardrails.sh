#!/bin/bash
# Checks a built Touch Grass .app against the platform guardrails of the v1 PRD:
#   PLAT-04  no location usage description and no location framework linked
#   PLAT-03  no Apple Health or Apple Watch framework linked
#   PLAT-05  nothing linked from outside the OS (no third-party SDK)
#   BATT-01  no background modes
#   DATA-01  entitlements limited to CloudKit in the private database (no iCloud Drive, no key-value store)
#   PRIV-01, PERM-06  purpose strings for the camera, motion, and adding to Photos only (notifications need none)
#   PRIV-03  a privacy manifest that declares no tracking, no tracking domains, and no collected data
#   PRIV-05  no image, text, speech, or machine-learning analysis framework linked
#   PLAT-06  no StoreKit, so no in-app purchase or subscription
#   PLAT-05, PRIV-02  no networking of its own: no URL loading, sockets, or web addresses; iCloud goes through CloudKit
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
usage=$(echo "$keys" | grep 'UsageDescription$' | sort | tr '\n' ' ')
if [ "$usage" != "NSCameraUsageDescription NSMotionUsageDescription NSPhotoLibraryAddUsageDescription " ]; then
  fail "purpose strings must be camera, motion, and adding to Photos only, found: $usage"
fi

manifest="$app/PrivacyInfo.xcprivacy"
if [ ! -f "$manifest" ]; then
  fail "no privacy manifest (PrivacyInfo.xcprivacy)"
else
  manifest_problems=$(plutil -convert json -o - "$manifest" | python3 -c '
import json, sys
manifest = json.load(sys.stdin)
if manifest.get("NSPrivacyTracking") is not False:
    print("the privacy manifest must declare no tracking")
if manifest.get("NSPrivacyTrackingDomains", []) != []:
    print("the privacy manifest lists tracking domains")
if manifest.get("NSPrivacyCollectedDataTypes", None) != []:
    print("the privacy manifest must declare no collected data")
')
  if [ -n "$manifest_problems" ]; then
    while IFS= read -r problem; do fail "$problem"; done <<< "$manifest_problems"
  fi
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
  for framework in CoreLocation CoreLocationUI MapKit HealthKit WatchConnectivity WeatherKit \
    Vision VisionKit CoreML NaturalLanguage Speech SoundAnalysis CreateML FoundationModels Translation StoreKit; do
    if echo "$libraries" | grep -q "/$framework.framework/"; then
      fail "$(basename "$binary") links $framework"
    fi
  done
  outside=$(echo "$libraries" | grep -v -e '^/System/Library/' -e '^/usr/lib/' -e '^@rpath/TouchGrass.debug.dylib$' || true)
  if [ -n "$outside" ]; then
    fail "$(basename "$binary") links libraries from outside the OS: $(echo "$outside" | tr '\n' ' ')"
  fi

  # No networking of its own (PLAT-05, PRIV-02): sync reaches the Walker's private iCloud only through CloudKit, which
  # runs in the system, so the app needs no URL loading, no sockets, and no web address.
  imports=$(nm -u -arch all "$binary" 2>/dev/null | awk '{print $NF}' | sort -u)
  # shellcheck disable=SC2016 # the $ is a literal in Objective-C class symbol names, not an expansion
  network=$(echo "$imports" | grep -E -x \
    '_OBJC_CLASS_\$_(NSURLSession|NSURLConnection|NSURLSessionConfiguration|WKWebView|SFSafariViewController)|_nw_.*|_CFSocket.*|_CFStreamCreatePairWithSocket.*|_socket|_connect|_getaddrinfo' \
    || true)
  if [ -n "$network" ]; then
    fail "$(basename "$binary") uses networking: $(echo "$network" | tr '\n' ' ')"
  fi
  addresses=$(LC_ALL=C grep -a -o -E 'https?://[A-Za-z0-9./_-]+' "$binary" | sort -u || true)
  if [ -n "$addresses" ]; then
    fail "$(basename "$binary") holds web addresses: $(echo "$addresses" | tr '\n' ' ')"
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
