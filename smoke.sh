#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift test --package-path Packages/SolarClockKit
xcodebuild -project Sunfold.xcodeproj -list
for scheme in SunfoldWatch Sunfold; do
    args=(-project Sunfold.xcodeproj -scheme "$scheme" -derivedDataPath "$PWD/DerivedData")
    xcodebuild "${args[@]}" -showdestinations
    if [[ $scheme == SunfoldWatch ]]; then
        dest="generic/platform=watchOS Simulator"
        if [[ -n ${WATCH_ID:-} ]]; then dest="id=$WATCH_ID"; fi
    else
        dest="generic/platform=iOS Simulator"
        if [[ -n ${PHONE_ID:-} ]]; then dest="id=$PHONE_ID"; fi
    fi
    xcodebuild "${args[@]}" -destination "$dest" CODE_SIGNING_ALLOWED=NO build
done
products="$PWD/DerivedData/Build/Products"
phone="$products/Debug-iphonesimulator/Sunfold.app"
watch="$products/Debug-watchsimulator/SunfoldWatch.app"
test -x "$phone/PlugIns/SunfoldPhoneWidget.appex/SunfoldPhoneWidget"
test -x "$phone/Watch/SunfoldWatch.app/PlugIns/SunfoldWidget.appex/SunfoldWidget"
test -x "$watch/PlugIns/SunfoldWidget.appex/SunfoldWidget"
capture() {
    local id="$1" app="$2" bundle language date
    bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
    xcrun simctl bootstatus "$id" -b
    xcrun simctl install "$id" "$app"
    for language in en ru; do
        date=2026-12-22T11:20:00Z
        if [[ $language == ru ]]; then date=2026-06-21T20:00:00Z; fi
        xcrun simctl launch --terminate-running-process "$id" "$bundle" -demo Sterlitamak -utc "$date" -AppleLanguages "($language)" -AppleLocale "$language"
        sleep 8
        xcrun simctl io "$id" screenshot "$PWD/DerivedData/$bundle-$language.png"
    done
    xcrun simctl openurl "$id" sunfold://now
}
if [[ -n ${PHONE_ID:-} ]]; then capture "$PHONE_ID" "$phone"; fi
if [[ -n ${WATCH_ID:-} ]]; then capture "$WATCH_ID" "$watch"; fi
