---
title: "A failed camera zoom cannot be caught on Android, and release smoke tests go next to the Play-installed app"
author: Aviel
date: 2026-12-14
cost: { minutes: 17, tokens: 139400 }
id: l-51d74dd2
scope: repo
status: active
src: agent
touches:
  - pubspec.yaml
  - pubspec.lock
  - test/camera_zoom_test.dart
  - test/fake_camera_platform.dart
  - test/plate_camera_zoom_test.dart
  - test/scan_zoom_test.dart
  - lib/services/plate_camera.dart
  - android/app/build.gradle.kts
---

## Decided
The scan photos sent to reading are zoomed by the camera itself. Before an upload, the release build is smoke tested as a second app with its own id, because the copy installed from Google Play is signed by Google and a local release build cannot update it; uninstalling it would delete the scan history.

## Watch out
- The Android camera plugin does not throw when setting zoom fails; it reports on the camera's error stream. A follow-up that wants to correct the zoom shown on screen after a failure cannot rely on catching an exception.
- A checkout without the upload key signs a release build with the debug key, which is fine for this smoke test and not for upload.

In the code: PlateCamera.setZoom in lib/services/plate_camera.dart; temporary applicationIdSuffix in the release buildType of android/app/build.gradle.kts in a throwaway worktree, never committed.
