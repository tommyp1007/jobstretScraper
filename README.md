# JobScout MY

JobScout MY is a Flutter app that searches recent JobStreet Malaysia listings,
checks that each listing is located in Malaysia, and lets users filter, sort,
open, and export the results. The same Flutter project targets Windows,
Android, and iOS.

## Downloads

The installable Windows build is published on this repository's GitHub
Releases page.

- Windows: download `JobScoutMY-Setup-<version>.exe` and run the installer.
- Android and iOS remain buildable source targets; this release does not
  publish mobile installation packages.

The app needs an internet connection because searches are read directly from
JobStreet Malaysia.

## Flutter project

The cross-platform application is in [`flutter_app`](flutter_app). It includes:

- responsive desktop and phone layouts;
- Android internet permission and external-link support;
- iOS phone and iPad configuration;
- CSV export to Downloads on Windows and the share sheet on Android/iOS;
- launcher icons based on `icon_jobstreetwebscraper.png` for all three
  platforms;
- a Windows Inno Setup definition in `flutter_app/installer`;
- an unsigned iOS cloud-build workflow in `codemagic.yaml`.

## Build locally

Install the current stable Flutter SDK, then run these commands from
`flutter_app`:

```text
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```

Compile `flutter_app/installer/jobscout_my.iss` with Inno Setup after the
Windows release build to create the `.exe` installer.

An iOS build requires macOS with Xcode. The included Codemagic workflow runs
`flutter build ios --release --no-codesign` and packages the result as an IPA.

## Web prototype

The repository root also contains the earlier TypeScript web prototype. It can
be developed with Node.js 22 or newer using `npm install` and `npm run dev`.
