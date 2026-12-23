# Building Sunfold

[Back to Sunfold](../README.md)

## Run locally

Open [Sunfold.xcodeproj](../Sunfold.xcodeproj) in Xcode. Choose **Sunfold** with an iPhone simulator or **SunfoldWatch** with an Apple Watch simulator. Install the matching simulator runtimes in Xcode if needed.

| Target | Purpose |
| --- | --- |
| Sunfold | iPhone app |
| SunfoldPhoneWidget | Home Screen and Lock Screen widgets |
| SunfoldWatch | Apple Watch app |
| SunfoldWidget | Watch complications |
| SunfoldUITests | iPhone interface tests |

[SolarClockKit](../Packages/SolarClockKit) is a local Swift package. The Xcode project is checked in. Building it requires no Ruby tooling. The optional [project generator](../Project.rb) uses the xcodeproj gem 1.23 and overwrites project settings, so review the diff if you regenerate.

## Sign for physical devices

1. Register your own app identifiers and App Group. Keep the `.widget`, `.watchkitapp`, and `.watchkitapp.widget` suffixes that the project adds to the base identifier.
2. Create an untracked `Local.xcconfig` beside [Settings.xcconfig](../Settings.xcconfig). Replace these examples with your own values.

   ```xcconfig
   DEVELOPMENT_TEAM = YOURTEAMID
   SUNFOLD_ID = com.example.sunfold
   SUNFOLD_GROUP = group.$(SUNFOLD_ID)
   ```

3. Enable the same App Group for both apps and both extensions using [Group.entitlements](../Shared/Group.entitlements). Refresh the provisioning profiles.
4. Unlock both devices. Find their identifiers and run the device check from the repository root.

   ```sh
   xcrun devicectl list devices
   PHONE_ID="<phone UDID>" WATCH_ID="<watch UDID>" ./device-test.sh
   ```

The script builds the companion through the iPhone host, verifies signatures and group entitlements, then installs and launches the apps. It uses existing registrations. Device reports are in `DerivedData/Device`.

Each app shares its selected place locally with its own extension. Open both apps once to populate the widgets. If a widget keeps prompting you to open Sunfold, check the App Group.

**Follow iPhone** uses the latest place delivered through WatchConnectivity. Delivery is asynchronous. A preset or successful location request on the Watch overrides the phone. A location fix uses the source device’s time zone, refreshed on activation. A preset uses the city’s own time zone.

## Tests and screenshots

- Run `swift test --package-path Packages/SolarClockKit` for the calculation tests.
- Run `./smoke.sh` to run those tests, build both simulator apps without signing, and verify the embedded extensions.
- Choose **Product → Test** with the **Sunfold** scheme on an iPhone simulator to exercise seasonal previews, large Russian text, and polar fallback. Screenshots appear in the test results.

For automated captures, use fresh simulators to avoid replacing existing app data. Set either or both identifiers.

```sh
xcrun simctl list devices available
PHONE_ID="<iPhone simulator UUID>" WATCH_ID="<Watch simulator UUID>" ./smoke.sh
```

The script saves English daylight and Russian nighttime PNGs under `DerivedData` and tests the `sunfold://now` link.

To reproduce the README comparison, use the following launch arguments in a Debug scheme. Demo locations bypass storage and syncing.

| Season | Launch arguments |
| --- | --- |
| Winter | `-demo Sterlitamak -utc 2026-12-22T11:20:00Z` |
| Summer | `-demo Sterlitamak -utc 2026-06-21T11:20:00Z` |
| Winter evening | `-demo Sterlitamak -utc 2026-12-22T16:20:00Z` |

## Manual checks

- Test a small screen at the largest accessibility size. Inspect the dial and slider with VoiceOver.
- Deny location access, choose a preset, then allow a fresh fix. Check Tromsø in both seasons.
- On Watch, check cold launch without the phone, Crown feedback at each anchor, dim and wake, background reset, local override, and a complication tap during preview.
- Compare two rectangular complication captures several minutes apart within one live hour. Verify progress, tint, and privacy redaction on hardware.
