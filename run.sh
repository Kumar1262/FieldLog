#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mode=${1:-run}
case "$mode" in
  run|test|offline) ;;
  *) echo "Usage: ./run.sh [run|test|offline]" >&2; exit 2 ;;
esac

# Prefer a booted iPhone. Otherwise pick the highest available iOS major version.
device=${DEVICE_ID:-$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
phones = [(int(r.split(".iOS-")[1].split("-")[0]), d)
          for r, group in devices.items() if ".iOS-" in r
          for d in group if d["name"].startswith("iPhone")]
eligible = [(v, d) for v, d in phones if v >= 17]
if not eligible:
    sys.exit("Install an iOS 17+ iPhone simulator in Xcode first.")
print(max(eligible, key=lambda pair: (pair[1]["state"] == "Booted", pair[0]))[1]["udid"])
')}
xcrun simctl bootstatus "$device" -b
args=(-project FieldLog.xcodeproj -scheme FieldLog -destination "platform=iOS Simulator,id=$device" -derivedDataPath .build)
if [[ "$mode" == test ]]; then
  exec xcodebuild "${args[@]}" -parallel-testing-enabled NO test
fi
xcodebuild "${args[@]}" -quiet build
open -a Simulator --args -CurrentDeviceUDID "$device"
xcrun simctl install "$device" .build/Build/Products/Debug-iphonesimulator/FieldLog.app
if [[ "$mode" == offline ]]; then
  xcrun simctl launch --terminate-running-process "$device" com.kumar1262.FieldLog -offline
else
  xcrun simctl launch --terminate-running-process "$device" com.kumar1262.FieldLog
fi
