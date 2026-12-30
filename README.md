# Orin Tick

A single countdown timer for iPhone running iOS 26 or later. Built with SwiftUI, AlarmKit and WidgetKit.

Tap a preset to start it immediately and replace the current countdown. Long-press to edit, copy or delete it. Presets are sorted by last use. Tap **+** to run a one-off timer or save a preset.

Settings offers four sounds at 20 gain levels. The default is 15%. Changes apply to the next timer. Actual loudness depends on the system alarm volume.

## Build

Open OrinTick.xcodeproj in Xcode 26. Select a signing team and unique bundle identifiers for both targets before running on a device. Allow alarms when prompted.

[GitHub Actions](https://github.com/de1mos242/orin-tick/actions) builds both targets on macOS and packages an unsigned IPA. Installation on a physical iPhone requires signing.

Each successful build of `master` publishes [a GitHub release](https://github.com/de1mos242/orin-tick/releases) tagged `build-<run number>.<attempt>`. This includes manual runs on `master`. Other branches only produce temporary Actions artifacts.

[Download the latest unsigned IPA](https://github.com/de1mos242/orin-tick/releases/latest/download/OrinTick-unsigned.ipa)

## Verification

Run `python3 Tests/sounds.py` to check project references, widget embedding and all 80 WAV files. The browser checks in Tests require a running SwiftUI preview on port 3621, Chromium, Playwright and Pillow. Check alarm delivery, sound levels, lock screen controls and Dynamic Island on a compatible iPhone.
