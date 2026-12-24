<h1 align="center">Sunfold</h1>
<p align="center">
  An offline seasonal clock for iPhone and Apple Watch<br>
  <strong>iOS 17+</strong> · <strong>watchOS 10+</strong> · <a href="LICENSE">MIT</a>
</p>

## How long is an hour today?

Sunfold divides daylight into twelve hours and night into another twelve. On the seasonal dial, sunrise is **06:00** and sunset is **18:00**. At **17:00**, you have one daylight hour left. How many minutes that gives you depends on where you are and the time of year.

<p align="center">
  <img src="docs/screenshots/winter.png" width="36%" alt="December 22 in Sterlitamak at 4:20 PM. The seasonal dial reads 16:58, with 39 minutes until sunset.">
  &nbsp;&nbsp;
  <img src="docs/screenshots/summer.png" width="36%" alt="June 21 in Sterlitamak at 4:20 PM. The seasonal dial reads 14:07, with 331 minutes until sunset.">
</p>
<p align="center"><em>Sterlitamak at 4:20 PM. A daylight hour lasts 37 minutes in December and 85 minutes in June.</em></p>

## Try it on iPhone

Choose a city and tap **One hour before sunset**. Switch between **June 21** and **December 22**. The dial holds at 17:00 while the local time changes underneath it.

Drag around the dial to try another hour. Tap the duration to see how fast seasonal time is passing, or tap **Now** to return to live time.

## On Apple Watch

<p align="center">
  <img src="docs/screenshots/watch-winter.png" width="28%" alt="December afternoon on Apple Watch. Seasonal time is 16:58 and an hour lasts 37 minutes.">
  &nbsp;
  <img src="docs/screenshots/watch-summer.png" width="28%" alt="June afternoon on Apple Watch. Seasonal time is 14:07 and an hour lasts 85 minutes.">
  &nbsp;
  <img src="docs/screenshots/watch-night.png" width="28%" alt="December night on Apple Watch. Seasonal time is 21:09 and an hour lasts 83 minutes.">
</p>
<p align="center"><em>The same two afternoons on the wrist, followed by a winter evening. The arc turns blue after sunset.</em></p>

Turn the Digital Crown to preview another time. Tap **Now** or wait eight seconds to return. Tap the live reading to switch between the length of an hour and the next solar event.

Choose **Follow iPhone** to use the phone’s selected location, or pick a place directly on the Watch. The clock works even when your phone is out of reach.

## Widgets and complications

| Where | Seasonal hour layouts |
| --- | --- |
| iPhone Home Screen | Small, medium, large |
| iPhone Lock Screen | Inline, circular, rectangular |
| Apple Watch faces | Inline, circular, rectangular, corner |

Open the app once on each device to share its selected place with its widgets. Tap any widget or complication to open the live clock.

## Privacy and accuracy

Sunfold calculates solar time on your devices. It works with a preset city or a one-time location request. There are no accounts, analytics, servers, or continuous location updates.

Sunrise and sunset are estimates for a level horizon. Weather and terrain can shift what you see. When the Sun doesn’t reliably cross the horizon, Sunfold switches to **transit time**, using solar noon and midnight as anchors.

<details>
<summary>Calculation and refresh limits</summary>

The model uses a solar center at −50 arcminutes and supports years 1800–2199. A transition into or out of polar day or night can omit a single crossing. The meridian is undefined at the poles.

WidgetKit controls refresh timing. Sunfold groups very short hours and shows a fixed end time when progress updates are delayed. If the timeline runs out, reopen the app on that device.

</details>

## Build from source

Open [Sunfold.xcodeproj](Sunfold.xcodeproj) in Xcode and run the **Sunfold** or **SunfoldWatch** scheme on a simulator. The solar calculations live in [SolarClockKit](Packages/SolarClockKit), a local Swift package.

```sh
swift test --package-path Packages/SolarClockKit
```

## Fastlane and TestFlight

Run one command from the repository root. The helper installs the locked gems on first use. For direct commands, use the Ruby in `.ruby-version` and run `bundle config set --local path vendor/bundle` followed by `bundle install`. Signed builds require an Xcode account and [local signing settings](docs/Development.md#sign-for-physical-devices).

| Command | Fastlane equivalent after setup | What it does |
| --- | --- | --- |
| `./release.sh verify` | `bundle exec fastlane ios verify` | Run the solar calculation tests. |
| `./release.sh archive` | `bundle exec fastlane ios archive` | Test, build and verify a signed archive in `DerivedData/Releases`. |
| `./release.sh beta` | `bundle exec fastlane ios beta` | Test, archive and **upload the working tree to TestFlight**. |

For a local release, check `git status` first. For [GitHub Actions](docs/Development.md#release-tags-on-github), a manual run on `main` only archives. Pushing a new release tag queues a TestFlight upload on the dedicated Mac runner. Choose one upload path per build.

[Device signing, simulator captures, testing, and TestFlight releases](docs/Development.md) · [MIT license](LICENSE)
