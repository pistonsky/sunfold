# Sunfold

Work from the repository root. The iPhone app embeds the Watch app and both apps have WidgetKit extensions. Open `Sunfold.xcodeproj` directly. See [Development](docs/Development.md) for signing, simulator captures and release procedures.

## Fastlane

Prefer the helper, which selects the pinned RVM Ruby when available and installs the locked gems. The direct commands assume Bundler is configured for this project.

| Helper | Direct lane | Scope |
| --- | --- | --- |
| `./release.sh verify` | `bundle exec fastlane ios verify` | SolarClockKit tests |
| `./release.sh archive` | `bundle exec fastlane ios archive` | Tests, signed Release archive and embedded binary checks |
| `./release.sh beta` | `bundle exec fastlane ios beta` | All archive steps plus a real TestFlight upload |

- Use `./smoke.sh` for unsigned iPhone and Watch simulator builds and embedding checks. The verify lane alone only exercises the Swift package.
- Check `git status` before releasing. Local fastlane builds include uncommitted changes.
- Use beta or push a new release tag only for an authorized upload. A manual dispatch on main runs archive only. Check App Store Connect before retrying an interrupted upload.
- Keep `Local.xcconfig`, signing material, runner credentials and full build logs out of Git. The installed runner guard lives outside the checkout.
