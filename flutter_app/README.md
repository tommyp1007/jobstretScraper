# JobScout MY

A Flutter app for Android, iOS, and Windows that finds recent developer jobs on
JobStreet Malaysia.

## What it does

- Searches up to 30 selected job keywords across the whole of Malaysia by
  default, with an optional Malaysian location for narrower searches.
- Preloads 21 software, mobile, full-stack, frontend, backend, multimedia,
  technical, technician, and testing keywords. Manually added keywords and
  removals stay saved on the device until the user changes or resets them.
- Verifies every returned listing has JobStreet's `MY` country code. There is
  no city or state allow-list, so every Malaysian state, federal territory,
  city, and district is included—including Kuching, Sarawak, and Selangor.
- Ranks exact title matches first, while optionally including relevant roles
  found through the title, teaser, classification, and related role terms.
- Keeps listings posted within the latest 7 days, newest first by default,
  with ascending/descending sorting by posted time or job title.
- Shows a live relative age such as "A few seconds ago" or "12 minutes ago",
  together with the Malaysia date and time.
- Supports direct-only or related-role matching and 100, 200, or 300 results.
- Provides draggable, always-visible scrollbars for setup and result lists.
- Shows 100 results per page with local filtering and work-arrangement filters.
- Keeps at least one available match per searched keyword when applying the
  result cap, so quieter custom searches are not crowded out by broad terms.
- Opens the original JobStreet listing in the device browser.
- Exports displayed jobs to Downloads on Windows or to the native share/save
  sheet on Android and iOS.
- Uses a two-tab, touch-friendly phone layout and the existing split-pane layout
  on larger screens.
- Provides persistent bright and night display modes, plus a compact responsive
  result toolbar that leaves more vertical room for listings on every platform.

## Android

Install Android Studio and its Android SDK, connect an Android phone with USB
debugging enabled, and enable Windows Developer Mode so Flutter plugins can use
symbolic links. Then run:

```powershell
flutter pub get
flutter build apk --release
flutter install
```

The directly installable APK is created at
`build/app/outputs/flutter-apk/app-release.apk`. For Google Play, configure a
release signing key first, then use `flutter build appbundle --release` and
upload the resulting AAB.

## iOS

iOS builds must be made on a Mac with Xcode. Copy or clone the project onto the
Mac, then run:

```bash
flutter pub get
open ios/Runner.xcworkspace
```

In Xcode, select the Runner target, choose your Apple development team under
Signing & Capabilities, connect the iPhone, and press Run. A free personal Apple
Developer account is sufficient for testing on your own device. For TestFlight
or App Store distribution, configure an App Store bundle ID and run
`flutter build ipa --release` after signing is set up.

## Windows

Run `flutter build windows --release`, then compile
`installer/jobscout_my.iss` with Inno Setup to create the installer.

The scraper uses JobStreet's public search pages. If JobStreet changes its page
format or access rules, the parsing logic may need to be updated.
