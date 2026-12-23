#!/bin/bash
# Runs the package unit tests and builds the sample app on an available iPhone simulator.
# Result bundles go to $RESULTS_DIR (default build/results).
set -euo pipefail

derived_data="${DERIVED_DATA:-build/DerivedData}"
results="${RESULTS_DIR:-build/results}"
mkdir -p "$results"

device_id="$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
runtimes = json.load(sys.stdin)["devices"]
ios = sorted((r for r in runtimes if ".iOS-" in r), key=lambda r: [int(p) for p in r.split(".iOS-")[1].split("-")])
for runtime in reversed(ios):
    phones = [d for d in runtimes[runtime] if d["name"].startswith("iPhone")]
    if phones:
        print(phones[0]["udid"])
        break
')"
if [[ -z "$device_id" ]]; then
    echo "No available iPhone simulator" >&2
    exit 1
fi
echo "Simulator: $device_id"

xcodebuild test -quiet \
    -scheme AppsFlyerAdobeAEPExtension \
    -destination "id=$device_id" \
    -derivedDataPath "$derived_data" \
    -resultBundlePath "$results/package-tests.xcresult"

xcodebuild build -quiet \
    -project AdobeAEPSample/AdobeAEPSample.xcodeproj \
    -scheme "Adobe AEP Sample" \
    -destination "id=$device_id" \
    -derivedDataPath "$derived_data" \
    -resultBundlePath "$results/sample-build.xcresult" \
    CODE_SIGNING_ALLOWED=NO
