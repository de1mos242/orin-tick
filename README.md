# Orin Tick

A single countdown timer for iPhone running iOS 26 or later. Built with SwiftUI, AlarmKit and WidgetKit.

Tap a preset to start it immediately and replace the current countdown. Long-press to edit, copy or delete it. Presets are sorted by last use. Tap **+** to run a one-off timer or save a preset.

When time is up, tap the dial or **Stop** to silence the alarm. The repeat icon starts the same duration again. Stopping from the Lock Screen or Notification Center also resets the app to the original duration.

Settings offers four sounds at 20 gain levels. The default is 15%. Changes apply to the next timer. Actual loudness depends on the system alarm volume.

## Build

Open OrinTick.xcodeproj in Xcode 26. Select a signing team and unique bundle identifiers for both targets before running on a device. Allow alarms when prompted.

[GitHub Actions](https://github.com/de1mos242/orin-tick/actions) builds both targets on macOS and packages an unsigned IPA. Installation on a physical iPhone requires signing.

Each successful build of `master` publishes [a GitHub release](https://github.com/de1mos242/orin-tick/releases) tagged `build-<run number>.<attempt>`. This includes manual runs on `master`. Other branches only produce temporary Actions artifacts.

[Download the latest unsigned IPA](https://github.com/de1mos242/orin-tick/releases/latest/download/OrinTick-unsigned.ipa)

## Verification

Run `python3 Tests/sounds.py` to check project references, widget embedding and all 80 WAV files. The browser checks in Tests require a running SwiftUI preview on port 3621, Chromium, Playwright and Pillow. Check alarm delivery, sound levels, lock screen controls and Dynamic Island on a compatible iPhone.

## Install a release using a Mac

Use a Mac where you are allowed to sign personal apps. You need full Xcode 26 or newer, a personal Apple Account in Xcode Settings → Accounts, and a trusted iPhone with Developer Mode enabled. Select your Personal Team and create an Apple Development certificate under Manage Certificates if needed. Do not select an employer's team.

Download the [installer folder](https://github.com/de1mos242/orin-tick/tree/master/Installer) or use it from a checkout. Run one of these commands from that folder:

```sh
python3 install.py ~/Downloads/OrinTick-unsigned.ipa
python3 install.py
```

With no file argument, the installer downloads the latest unsigned IPA. The installer automatically selects a single available iPhone and prompts for a choice only when several are available. Enter your personal Team ID when prompted. You can also pass it with `--team ABCDE12345`. For a development certificate, the subject's organizational unit (OU) contains the team ID:

```sh
security find-certificate -a -c "Apple Development" -p | openssl crl2pkcs7 -nocrl -certfile /dev/stdin | openssl pkcs7 -print_certs -noout
```

The installer builds temporary empty targets to let Xcode register the device and request two matching profiles. It changes the downloaded app and widget identifiers in a temporary directory, signs both with Keychain, verifies the signatures, and installs the release binaries using devicectl. It never requests your Apple Account password. Keep the same team for updates. Personal Team profiles typically expire after seven days. Rerun the installer to renew. If prompted, trust your developer identity on the phone under Settings → General → VPN & Device Management.

Use `python3 install.py --check path/to/OrinTick-unsigned.ipa` to validate packaging and compile only the unsigned helper without a phone or account.

## Timer controls and sound

Tap Stop on the Lock Screen or in the expanded Dynamic Island to cancel the countdown. A compact Dynamic Island can be expanded by touching and holding it. When the alarm rings, iOS presents the system stop control.

Preview Sound uses media playback, including in Silent Mode. The preview can sound louder or quieter than the actual alarm. Turn up media volume if needed. Switching to a different sound or leaving Settings stops the preview.

## Appearance

Open Settings → Appearance to preview a palette. The selection is saved on the iPhone. Dusk, Lagoon, Apricot, Moss and Glacier are joined by five palettes inspired by editor themes: Darcula, Monokai, IntelliJ Light, Nord and Solarized. The app updates immediately. Each Live Activity retains the accent selected when its countdown started.

Native controls use Liquid Glass on iOS 26. The browser preview uses translucent shapes instead.
