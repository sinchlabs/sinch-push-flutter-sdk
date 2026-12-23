<img src="https://raw.githubusercontent.com/sinchlabs/sinch-push-flutter-sdk/main/assets/icon.svg" width="64" height="64" alt="Sinch Push">

# sinch_push

Sinch Push notifications for Flutter on Android and iOS. A thin plugin over the native Sinch Push
SDKs: identity, notification permission, foreground and background messages, notification taps and
delivery reports.

Version **0.1.0-dev.2** is a development preview.

## Requirements

- Flutter 3.44 or later, with Swift Package Manager enabled for iOS (the default)
- Android 7.0 (API 24, with one extra step in the guide) or later, compileSdk 35 or later, JDK 17 or later, Kotlin 2.3 or later, Firebase
  Cloud Messaging
- iOS 16 or later, Xcode 16.3 or later
- A Sinch project set up for push, with your FCM credentials and APNs key

## Example

```dart
import 'package:sinch_push/sinch_push.dart';

final push = SinchPush.instance;

await push.initialize(const SinchPushConfig(
  clientId: '<CLIENT_ID>',
  projectId: '<PROJECT_ID>',
  configId: '<CONFIG_ID>',
  region: SinchRegion.eu1,
));
// The digest comes from your backend. Never put the signing secret in the app.
await push.setIdentity(SinchIdentity.selfSigned(userId: userId, digest: digest));
await push.requestPermission();
push.onMessage.listen((message) => print(message.data));
push.onMessageOpened.listen((message) => print(message.data));
```

iOS needs a few lines in `AppDelegate`, and Android needs your `google-services.json`.

## Set up with a coding agent

Paste this into your coding agent, in your app:

```text
Add Sinch push notifications to this app by following https://github.com/sinchlabs/sinch-push-flutter-sdk/blob/v0.1.0-dev.2/INTEGRATION.md
```

## Links

- [Integration guide](https://github.com/sinchlabs/sinch-push-flutter-sdk/blob/v0.1.0-dev.2/INTEGRATION.md):
  setup, troubleshooting and limitations
- [Example app](https://github.com/sinchlabs/sinch-push-flutter-sdk/tree/v0.1.0-dev.2/example)
- [Changelog](https://github.com/sinchlabs/sinch-push-flutter-sdk/blob/v0.1.0-dev.2/CHANGELOG.md)
- [Issues](https://github.com/sinchlabs/sinch-push-flutter-sdk/issues)

## Licence

This package is licensed under [Apache-2.0](https://github.com/sinchlabs/sinch-push-flutter-sdk/blob/v0.1.0-dev.2/LICENSE).
It depends on the [Sinch Push SDK for Android](https://github.com/sinchlabs/sinch-push-android-sdk)
(Apache-2.0) and the [Sinch Push SDK for iOS](https://github.com/sinchlabs/sinch-push-ios-sdk) (MIT).
