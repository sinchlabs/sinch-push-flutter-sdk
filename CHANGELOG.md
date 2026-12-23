## 0.1.0

* First release for Android and iOS: identity, notification permission,
  foreground and background messages, notification taps and delivery reports
  through the native Sinch Push SDKs (Android 2.2.2, iOS 1.3.2).
* The code is the same as in 0.1.0-dev.2. See the entries below when you update
  from a development preview.
* Known limitation: delivery reports from the iOS Notification Service Extension
  are not available yet.

## 0.1.0-dev.2

* Native SDKs: Android 2.2.2 and iOS 1.3.2. **If your iOS app has the
  Notification Service Extension, set its Sinch package to exactly 1.3.2 too.**
* Fixed: after a different user signed in without a logout, the device kept
  getting the previous user's pushes.
* **Breaking:** `SinchRegion` is a class now. `SinchRegion.eu1` and
  `SinchRegion.us1` work as before, `SinchRegion.values` is gone.
* New: `SinchRegion.custom` for a project outside of the standard regions.
* New: `SinchPushConfig.relayEnabled`, off by default. Ask Sinch whether it is
  available for your project.
* Guide: an extra step for Android 7.0 (API 24), where signing in failed because
  the system does not know the root certificate of Sinch's servers.

## 0.1.0-dev.1

* First development preview for Android and iOS: initialization, identity,
  notification permission, foreground and background messages, notification taps
  and delivery reports through the native Sinch Push SDKs.
* Known limitation: delivery reports from the iOS Notification Service Extension
  are not available yet.
