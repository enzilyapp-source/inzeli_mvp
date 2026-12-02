# iOS startup compatibility — 2 December 2026

## Observed failure and scope

Store version 10.0.36 (44) was reported to close immediately on some iPhones.
The connected physical iPhone successfully opened the installed App Store copy;
its live log did not show a crash in that attempt. This does not clear other
devices. Account metadata was inspected read-only; no player was impersonated,
logged in through a generated token, edited, reset or deleted.

The archived build 44 plist lacks `UIApplicationSceneManifest`. A fresh simulator
build of the production entrypoint with the same pre-fix AppDelegate/manifest
reproduced an immediate exit on iOS 27.2 before login. UIKit logged:

> Application failed to launch: UIScene life cycle is required for apps built with this SDK.

This confirms a startup compatibility defect. The affected player's iOS version
and crash report are still needed to attribute their particular failure to it.
The initially installed simulator binary was the isolated score lab, so its
startup was not used as evidence for the production entrypoint.

## Fix

- `ios/Runner/Info.plist` declares a single application scene using
  `FlutterSceneDelegate` and the existing `Main` storyboard.
- `ios/Runner/AppDelegate.swift` registers plugins in
  `didInitializeImplicitFlutterEngine`, using `engineBridge.pluginRegistry`.
  The game notification channel uses that engine's messenger rather than
  `AppDelegate.window`, which is not the scene's window.
- Notification channel methods and arguments remain the same. Minimum iOS stays
  15.0. No Android, database, server or account mutation is part of this fix.

Reference: [Flutter UIScene migration](https://docs.flutter.dev/release/breaking-changes/uiscenedelegate).

## Verification and delivery boundary

An arm64 Xcode simulator build succeeded using the installed Flutter 3.38.7.
After installing it, the production entrypoint reached the login screen and
remained running on iOS 27.2. On iOS 26.2 it restored the existing simulator
session and rendered the home/profile UI. No physical iOS 27 device was tested.
The generic Flutter simulator command hits a separate dual-architecture tooling
error; targeted arm64 Xcode builds were used without changing project architecture
settings. Plist validation and `git diff --check` passed.

`flutter build ios --release --no-codesign --target lib/main.dart` also succeeded;
the resulting device app contains the scene manifest and retains minimum iOS
15.0. This is an unsigned validation build, not an uploadable hotfix IPA.

Existing release 44 AAB/IPA/archive files remain unchanged and do not contain
this fix. A signed new-version release and store submission are required. A
server push cannot update the installed iOS startup configuration. The working
tree also contains earlier unpublished December features with backend migration
requirements; do not silently bundle or deploy those as part of a startup hotfix.
