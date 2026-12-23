# sinch_push example

A test app for [`sinch_push`](https://pub.dev/packages/sinch_push): fields for the configuration,
identity and permission buttons, an event log, and a background handler that prints. It also includes
`firebase_messaging`, to show that both work in one app.

## Set up

1. Create a Firebase project with an Android app `com.sinch.push.flutter.example` and put its
   `google-services.json` into `android/app/`. The file is ignored by git. The Android app does not
   build without it.
2. For iOS, choose your team in Xcode. To receive pushes you need your own bundle ID with the Push
   Notifications capability, and your own App Group (it appears in both entitlements files and both
   `Info.plist` files). `GoogleService-Info.plist` is optional and only used by `firebase_messaging`.
3. Register your FCM credentials and APNs key in your Sinch project. If you changed the application or
   bundle ID, use it in Firebase and Sinch too.

## Run

```sh
flutter run \
  --dart-define=SINCH_CLIENT_ID=... \
  --dart-define=SINCH_PROJECT_ID=... \
  --dart-define=SINCH_CONFIG_ID=... \
  --dart-define=SINCH_REGION=eu1 \
  --dart-define=SINCH_USER_ID=... \
  --dart-define=SINCH_DIGEST=...
```

Every value can also be typed into the app. `SINCH_LANGUAGE` is optional. The digest is the lowercase
hex HMAC-SHA512 of the user ID, computed outside the app. Never put the signing secret into it.

The setup steps for your own app are in the
[integration guide](https://github.com/sinchlabs/sinch-push-flutter-sdk/blob/v0.1.0-dev.2/INTEGRATION.md).
