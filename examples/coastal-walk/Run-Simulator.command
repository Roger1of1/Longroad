#!/bin/bash
# Local, independent WidgetKit experiment. Do not point this at an existing simulator.
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(uname -s)" != "Darwin" ]; then
    echo "Requires macOS with Xcode and an iOS 17+ Simulator runtime." >&2
    exit 2
fi
family=${1:-small}
case "$family" in small|medium) ;; *) echo 'Use small or medium' >&2; exit 2;; esac
xcodebuild -version
xcrun --find simctl >/dev/null
work="$(mktemp -d "$HOME/Library/Caches/RoadLab.XXXXXXXX")"
echo "Output: $work"
xcrun simctl list -j > "$work/devices.json"
# Select a compatible phone on the latest installed iOS runtime.
python3 - "$work/devices.json" > "$work/runtime.txt" <<'PY'
import json,sys
data=json.load(open(sys.argv[1]))
def ver(r):return tuple(int(s) for s in r['version'].split('.'))
runtimes=sorted((r for r in data['runtimes'] if r['isAvailable'] and '.iOS-' in r['identifier'] and ver(r)>=(17,)),key=ver,reverse=True)
if not runtimes:sys.exit("Install an iOS 17+ simulator runtime in Xcode.")
for rt in runtimes:
    devs=[d for d in rt.get("supportedDeviceTypes",[]) if d.get('name','').startswith('iPhone')]
    if not devs:
        devs=[d for d in data['devicetypes'] if d.get('name','').startswith('iPhone') and d.get('minRuntimeVersion',0)<=sum(n*256**(2-i) for i,n in enumerate(ver(rt)))<=d.get('maxRuntimeVersion',2**32)]
    if devs:
        p=next((d for d in devs if d['name']=='iPhone 17 Pro'),devs[0])
        print(rt['identifier']);print(p['identifier']);break
else:sys.exit('No compatible iPhone simulator found.')
PY
runtime=$(sed -n '1p' "$work/runtime.txt")
model=$(sed -n '2p' "$work/runtime.txt")
udid=$(xcrun simctl create "RoadLab-$family-$(date +%s)" "$model" "$runtime")
echo "$udid" > "$work/udid"
echo "Fresh simulator: $udid"
# Keep the new simulator and the xcresult for inspection. Never erase or delete an existing device.
xcrun simctl boot "$udid"
open -a Simulator --args -CurrentDeviceUDID "$udid"
xcrun simctl bootstatus "$udid" -b
xcrun simctl ui "$udid" appearance light
set +e
xcodebuild test -project SceneryLab.xcodeproj -scheme SceneryLab -configuration Debug \
    -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$work/Build" \
    -parallel-testing-enabled NO -resultBundlePath "$work/Widget.xcresult" \
    -only-testing:SceneryUITests/WidgetSimCheckTests/testPlaceTheDrawnFigureWidgets \
    2>&1 | tee "$work/test.log"
rc=${PIPESTATUS[0]}
set -e
if [ -d "$work/Widget.xcresult" ]; then
    xcrun xcresulttool export attachments --path "$work/Widget.xcresult" --output-path "$work/Evidence" || true
fi
xcrun simctl io "$udid" screenshot "$work/final.png" || true
echo "Results: $work"
open "$work"
if [ "$rc" -ne 0 ]; then echo "Build or placement failed. Inspect test.log and any captured screens."; exit "$rc"; fi
if ! grep -q "step .*compare-15" "$work/test.log"; then echo "No final comparison captures. Inspect the simulator manually."; exit 3; fi
echo "Captured A and B. Check compare-* for an unchanged A, walking B, and no black frames."
