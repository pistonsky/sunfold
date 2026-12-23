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

## TestFlight releases

Use a Mac with Xcode, Ruby 3.3.12 and Bundler 2.5.22. Sign in to Xcode with a developer account that can upload Sunfold builds. Configure the signing team in `Local.xcconfig` as described above. The release helper uses the pinned RVM Ruby when installed, otherwise it uses your shell's Ruby. It installs the locked gems under `vendor/bundle` on first use.

| Command | Result |
| --- | --- |
| `./release.sh verify` | Run SolarClockKit tests |
| `./release.sh archive` | Run tests, build a signed Release archive and verify the signature, Watch app and widget executables |
| `./release.sh beta` | Run the archive lane and upload the result to App Store Connect for TestFlight |

Run **one** command from the repository root. Each archive gets a new folder in `DerivedData/Releases`. The beta lane builds the current working tree, including uncommitted changes. Check `git status` before releasing.

The [Fastfile](../fastlane/Fastfile) uses Xcode automatic provisioning and limits uploads to `dev.pistonsky.sunfold`. The [export settings](../fastlane/TestFlight.plist) let Xcode manage build numbers during upload. Check the final number and processing status in [App Store Connect](https://appstoreconnect.apple.com/). Uploading does not submit the app for App Review or configure tester groups.

If an upload is interrupted, check App Store Connect before retrying to avoid duplicate builds. Keep signing keys, profiles, and account credentials outside Git.

### Release tags on GitHub

[Sunfold TestFlight](https://github.com/pistonsky/sunfold/actions/workflows/testflight.yml) runs on the dedicated `sunfold-release-mac` runner. **Run workflow** on `main` tests signing and archiving without uploading. A newly pushed version tag runs `./release.sh beta`. Ordinary pushes, pull requests, tag updates and deletions do not release builds.

1. Merge reviewed changes into `main`. Set the marketing version consistently across the four app and extension targets. Tags identify the release but do not rewrite Xcode versions.
2. Verify that the Mac is awake, the runner is online, and the Xcode signing account is available.
3. Tag the reviewed commit on `main`. For example, these commands **start a TestFlight upload** for the first beta of version 1.0.1.

   ```sh
   git fetch origin main
   git tag -a v1.0.1-beta.1 origin/main -m "Sunfold 1.0.1 beta 1"
   git push origin refs/tags/v1.0.1-beta.1
   ```

Use a new tag for each build. Accepted examples include `v1.0`, `v1.0.1` and `v1.0-beta.4`. The tagged commit must be reachable from `main`. Check the run summary and App Store Connect before rerunning a failed upload.

### Runner maintenance

The runner needs Xcode, a signed-in developer account, the pinned Ruby and Bundler, and a private `~/.config/sunfold/Local.xcconfig` with the release team. Full build logs stay in `~/Library/Logs/Sunfold/<run-id>-<attempt>.log`. The next checkout cleans the workspace, including its archives.

Use a repository-scoped runner with no default labels. Install [the job guard](../fastlane/runner-guard.sh) **outside the checkout** and set `ACTIONS_RUNNER_HOOK_JOB_STARTED` to its absolute path in the runner's `.env`. Update the installed copy separately when changing the guard. Set `SUNFOLD_BUNDLE_PATH` to a private directory outside the checkout to reuse gems. Restart the runner after configuration changes.

A runner executes code as its macOS user. Prefer a dedicated release account or machine. Require approval for every external fork workflow, never approve untrusted code on this runner, and review changes to workflows, build scripts and dependencies before merging or tagging. A label and a hook do not isolate a runner from malicious code.
