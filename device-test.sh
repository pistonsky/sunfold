#!/bin/bash
# Use the team selected in Xcode and the existing local development profiles.
set -euo pipefail
cd "$(dirname "$0")"
: "${PHONE_ID:?Provide the connected iPhone UDID or name}"
root="$PWD/DerivedData/Device"
mkdir -p "$root"
settings=()
if [[ -n ${TEAM_ID:-} ]]; then settings+=("DEVELOPMENT_TEAM=$TEAM_ID"); fi
if [[ -n ${WATCH_ID:-} ]]; then
    xcrun devicectl device info details --device "$WATCH_ID" --timeout 30 \
        --json-output "$root/watch-details.json" >"$root/watch-details.log" || echo "Could not query Watch details"
    xcodebuild -project Sunfold.xcodeproj -scheme SunfoldWatch -showdestinations >"$root/watch-destinations.log" 2>&1 || true
fi
# Build the companion via its host even when the Watch is unavailable as a run destination.
xcodebuild -project Sunfold.xcodeproj -scheme Sunfold -configuration Debug \
    -destination 'generic/platform=iOS' -derivedDataPath "$root" ${settings[@]+"${settings[@]}"} build
phone="$root/Build/Products/Debug-iphoneos/Sunfold.app"
watch="$phone/Watch/SunfoldWatch.app"
widget="$watch/PlugIns/SunfoldWidget.appex"
phone_widget="$phone/PlugIns/SunfoldPhoneWidget.appex"
test -x "$phone_widget/SunfoldPhoneWidget"
test -x "$widget/SunfoldWidget"
codesign --verify --deep --strict "$phone"
group=$(plutil -extract SunfoldGroup raw "$watch/Info.plist")
for product in "$phone" "$phone_widget" "$watch" "$widget"; do
    test "$(plutil -extract SunfoldGroup raw "$product/Info.plist")" = "$group"
    echo "$(basename "$product") minimum OS $(plutil -extract MinimumOSVersion raw "$product/Info.plist")"
    entitlements=$(codesign -d --entitlements - "$product")
    if ! grep -Fq "$group" <<< "$entitlements"; then
        echo "Missing signed App Group $group in $product" >&2
        exit 1
    fi
done
run_app() {
    local device="$1" app="$2" bundle
    bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
    echo "Installing $bundle"
    xcrun devicectl device install app --device "$device" "$app" --timeout 120 \
        --json-output "$root/$bundle-install.json" || return 1
    xcrun devicectl device info apps --device "$device" --bundle-id "$bundle" \
        --include-app-group-identifiers --json-output "$root/$bundle-app.json" || return 1
    xcrun devicectl device process launch --device "$device" "$bundle" \
        --json-output "$root/$bundle-launch.json" || return 1
    sleep 3
    xcrun devicectl device info processes --device "$device" --search "$(basename "$app" .app)" \
        --json-output "$root/$bundle-process.json" || return 1
}
status=0
run_app "$PHONE_ID" "$phone" || status=1
if [[ -n ${WATCH_ID:-} ]]; then run_app "$WATCH_ID" "$watch" || status=1; fi
exit "$status"
