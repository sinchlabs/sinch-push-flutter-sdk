# Add Sinch push notifications to a Flutter app

This guide is for a coding agent working in a customer's Flutter app. It describes `sinch_push`
**0.1.0** on Android and iOS.

Work through it in order. Each step says how to check whether it is already done, what to change and
how to verify it. Run every command from the root of the app. Do not reformat or "clean up" files
beyond what a step asks for. When you finish, give the customer the list of
[steps only a human can do](#steps-only-a-human-can-do) that are still open.

- [Rules](#rules)
- [Inputs](#inputs)
- [Preconditions](#preconditions)
- [Add the package](#add-the-package)
- [Android](#android)
- [iOS](#ios)
- [Dart](#dart)
- [With firebase_messaging](#with-firebase_messaging)
- [Test a push](#test-a-push)
- [Troubleshooting](#troubleshooting)
- [Limitations](#limitations)
- [Steps only a human can do](#steps-only-a-human-can-do)
- [Final checklist](#final-checklist)

## Rules

- **Never put the signing secret into the app**, its repository, its build settings or a log. The app
  receives only the finished digest of one user, from the customer's backend.
- Do not compute the digest in Dart, Kotlin or Swift, and do not write a placeholder backend inside
  the app.
- **Never invent** IDs, regions, bundle IDs, App Group names or Firebase files. Ask. If the customer
  cannot give a value yet, leave a `<PLACEHOLDER>` and report it.
- Do not commit `google-services.json`, `GoogleService-Info.plist` or other credential files where
  the project ignores them. Check with `git check-ignore -v <file>`, and do not change the ignore
  rules to force them in. If the project does not ignore them, ask the customer.
- Do not remove or replace existing push code. Add to it as described here.
- Do not ask for the notification permission at app start unless the customer wants that.

## Inputs

Ask the customer for all of these before you start:

| Input | Notes |
| --- | --- |
| Sinch client ID and project ID | |
| Sinch push config ID(s) | On iOS the config ID decides between **sandbox** and **production** APNs. Ask for both. Ask which one Android uses: if it has its own, pass it to Android builds with `--dart-define=SINCH_CONFIG_ID=...`. |
| Region | `eu1` or `us1`. If Sinch gave the customer host names of their own, use `SinchRegion.custom`. |
| How users are identified | **Self-signed**: your user ID plus a digest (lowercase hex HMAC-SHA512 of the user ID) that the customer's backend returns. Ask where the app gets it. **Anonymous**: no user ID. |
| `google-services.json` | For `android/app/`. Its package name must equal the app's `applicationId`. |
| `GoogleService-Info.plist` | Only if the app already uses Firebase on iOS. `sinch_push` does not need it: on iOS pushes come straight from APNs. |
| iOS bundle ID and Apple Developer team | |
| App Group ID | Only for the optional [Notification Service Extension](#ios-7-optional-notification-service-extension). |

The customer also needs a Sinch project set up for push, with their Firebase (FCM) credentials and
their APNs key registered in it. You cannot check this from the app.

## Preconditions

| Needs | Check |
| --- | --- |
| Flutter 3.44 or later (3.47 or later if the app sets `android.builtInKotlin=true`) | `flutter --version` and `grep builtInKotlin android/gradle.properties` |
| The app has `android/` and `ios/` | `ls android ios` |
| JDK 17 or later | `flutter doctor -v` (look for "Java version") |
| Android `minSdk` 24 or later, `compileSdk` 35 or later | `grep -n -e minSdk -e compileSdk android/app/build.gradle*`. `flutter.minSdkVersion` and `flutter.compileSdkVersion` are fine on a current Flutter. |
| Kotlin 2.3 or later (Flutter may require a newer one: 3.50 requires 2.4.10) | `grep -rn -e 'kotlin.*version' -e kotlin_version android/*.gradle*` |
| Xcode 16.3 or later | `xcodebuild -version` |
| iOS deployment target 16.0 or later | [iOS 2](#ios-2-deployment-target) |
| Swift Package Manager on in Flutter (the default) | [iOS 1](#ios-1-swift-package-manager-and-uiscene) |

Stop and tell the customer if the app already contains another Sinch push integration (the native
Sinch Push SDK set up by hand, a Sinch Chat SDK, or the React Native package). Two Sinch SDKs in one
app are not supported. If the app is an add-to-app module, or its iOS `AppDelegate` is not a Swift
subclass of `FlutterAppDelegate`, this package cannot be added as described here.

Before changing anything, build the app once for each platform you can. It tells you which failures
were there before.

```sh
flutter analyze
flutter build apk --release
flutter build ios --release --no-codesign
```

## Add the package

Check: `grep -n sinch_push pubspec.yaml`. If it is missing:

```sh
flutter pub add 'sinch_push:^0.1.0'
```

Verify: `flutter pub get` succeeds and `grep -n -A1 'sinch_push' pubspec.yaml` shows the version.

No native initialization code is needed on Android. iOS needs a few lines in `AppDelegate`. The
plugin pins the Sinch iOS SDK to exactly 1.3.2.

## Android

### Android 1. Firebase

Check: `ls android/app/google-services.json` and `grep -rn 'com.google.gms.google-services' android/*.gradle* android/app/build.gradle*`.
If both are there, go to Android 2.

1. Copy the customer's file to `android/app/google-services.json`.
2. Declare the Gradle plugin in `android/settings.gradle.kts`, inside the existing `plugins` block.
   Keep a version that is already there.
   ```kotlin
   id("com.google.gms.google-services") version "4.6.0" apply false
   ```
3. Apply it in `android/app/build.gradle.kts`, inside the existing `plugins` block:
   ```kotlin
   id("com.google.gms.google-services")
   ```

In Groovy files (`settings.gradle`, `app/build.gradle`) the lines are
`id "com.google.gms.google-services" version "4.6.0" apply false` and
`id "com.google.gms.google-services"`. A project that declares plugins with `classpath` in
`android/build.gradle` keeps that style.

Verify: the package name in the file matches the app.

```sh
grep -n 'applicationId' android/app/build.gradle*
grep -o '"package_name": *"[^"]*"' android/app/google-services.json
```

`Firebase.initializeApp()` in Dart is not needed for `sinch_push`.

### Android 2. Kotlin and the Sinch Maven repository

If the Kotlin Gradle plugin is older than 2.3, raise it (in `android/settings.gradle.kts`,
`id("org.jetbrains.kotlin.android") version "..."`; in old projects, `ext.kotlin_version`).

The Sinch Android SDK comes from its own Maven repository. The plugin adds it itself, so there is
normally nothing to do. **Only if** `android/settings.gradle*` sets `dependencyResolutionManagement`
with `PREFER_SETTINGS`, add it to that block's `repositories`, next to Flutter's own repository
(`https://storage.googleapis.com/download.flutter.io`), which such an app needs anyway.
`FAIL_ON_PROJECT_REPOS` is not supported: stop and tell the customer.

```kotlin
maven {
    url = uri("https://raw.githubusercontent.com/sinchlabs/sinch-push-android-sdk/master/releases")
    content { includeGroup("com.sinch.push.sdk") }
}
```

Gradle Isolated Projects is not supported.

### Android 3. Recommended: remove the unused foreground service

The Sinch SDK's manifest declares a `dataSync` foreground service for a feature this package keeps
switched off. Google Play asks apps to declare foreground service types, so remove it.

Check: `grep -n 'SinchPushSocketService' android/app/src/main/AndroidManifest.xml`.

In `android/app/src/main/AndroidManifest.xml`, add `xmlns:tools` to the root element, the permission
line next to the other permissions (or before `<application>`), and the service line inside
`<application>`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_DATA_SYNC" tools:node="remove"/>
    <application ...>
        <service android:name="com.sinch.push.sdk.socket.SinchPushSocketService" tools:node="remove"/>
    </application>
</manifest>
```

Keep the permission line out if anything else in the app uses a `dataSync` foreground service.

### Android 4. Existing FCM code

The plugin declares **no** `FirebaseMessagingService`. It listens to the FCM broadcast, so it works
next to the app's own service and next to `firebase_messaging`. It fetches the FCM token itself at
every process start and resume.

Check: `grep -rnE 'FirebaseMessagingService|MESSAGING_EVENT|SinchChat|SinchPushSDK' android/app/src`.

- **The app has a `FirebaseMessagingService`:** keep it, and do not forward anything to the Sinch SDK
  from it. It also receives Sinch messages, so ignore them at the top of `onMessageReceived`:
  ```kotlin
  override fun onMessageReceived(message: RemoteMessage) {
      if (message.data["owner"] == "sinch") return // handled by sinch_push
      // existing code
  }
  ```
- **The app declares an intent filter for `SinchChat`:** remove it. That action opens the plugin's tap
  activity.
- If the app turned FCM auto-init off, the token is fetched only after `setIdentity` succeeds.
- Do not set `com.sinch.push.flutter.AUTO_FCM` to `false` unless the customer asks to forward FCM to
  Sinch themselves. That setting stops the plugin's receiver and token fetch. It then needs
  `implementation("com.sinch.push.sdk:sinch-push-sdk:2.2.2")` in `android/app/build.gradle.kts`, the
  meta-data below inside `<application>`, and calls from the app's service to
  `com.sinch.push.sdk.SinchPushSDK.push.onNewToken(token)` and
  `com.sinch.push.sdk.SinchPushSDK.push.onMessageReceived(message)`. Messages with a notification
  block that arrive in the background then reach neither the Dart handler nor the delivery report,
  because FCM gives them to no service.
  ```xml
  <meta-data android:name="com.sinch.push.flutter.AUTO_FCM" android:value="false"/>
  ```

### Android 5. Only for Android 7.0 (API 24)

Skip this step when `minSdk` is 25 or later. Android 7.0 does not know the root certificate that Sinch's
servers use (ISRG Root X1, of Let's Encrypt), so `setIdentity` fails with `identityFailed` and
`UNAVAILABLE`. Android 7.1.1 and later have it. Raise `minSdk` to 25, or add the certificate:

```sh
mkdir -p android/app/src/main/res/raw android/app/src/main/res/xml
curl -fsS https://letsencrypt.org/certs/isrgrootx1.pem -o android/app/src/main/res/raw/isrg_root_x1.pem
openssl x509 -in android/app/src/main/res/raw/isrg_root_x1.pem -noout -fingerprint -sha256
# 96:BC:EC:06:26:49:76:F3:74:60:77:9A:CF:28:C5:A7:CF:E8:A3:C0:AA:E1:1A:8F:FC:EE:05:C0:BD:DF:08:C6
```

Create `android/app/src/main/res/xml/network_security_config.xml`. If the app has such a file (see
`android:networkSecurityConfig` in its manifest), add only the second `<certificates>` line to it:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config>
        <trust-anchors>
            <certificates src="system" />
            <certificates src="@raw/isrg_root_x1" />
        </trust-anchors>
    </base-config>
</network-security-config>
```

Then add `android:networkSecurityConfig="@xml/network_security_config"` to `<application>`.

### Android verification

```sh
flutter build apk --release
```

Nothing else is needed: the notification permission, the receiver and the tap activity are merged
into the app's manifest, and no R8 rules are required.

## iOS

### iOS 1. Swift Package Manager and UIScene

The package supports Swift Package Manager only.

```sh
flutter config --list | grep swift-package-manager   # "(Not set)" or "true" is fine
grep -n 'enable-swift-package-manager' pubspec.yaml  # must not be "false"
```

If it is off, run `flutter config --enable-swift-package-manager` (and remove the `false` from
`pubspec.yaml`). Other plugins may still use CocoaPods.

The app must have finished Flutter's UIScene migration **before** you edit `AppDelegate`, because an
edited `AppDelegate` is no longer migrated automatically.

```sh
grep -c 'UIApplicationSceneManifest' ios/Runner/Info.plist           # 1
grep -c 'FlutterImplicitEngineDelegate' ios/Runner/AppDelegate.swift # 1 or more
```

If either prints 0, follow
<https://docs.flutter.dev/release/breaking-changes/uiscenedelegate> first.

### iOS 2. Deployment target

Check: `grep -n IPHONEOS_DEPLOYMENT_TARGET ios/Runner.xcodeproj/project.pbxproj`. Every value must be
16.0 or later. To raise lower ones:

```sh
sed -i '' -E 's/IPHONEOS_DEPLOYMENT_TARGET = (8|9|1[0-5])\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 16.0;/g' ios/Runner.xcodeproj/project.pbxproj
```

If `ios/Podfile` exists, also set `platform :ios, '16.0'` in it. Tell the customer that the app no
longer installs on iOS 15 and older.

### iOS 3. Push Notifications and Background Modes

**Entitlement.** Check: `grep -n CODE_SIGN_ENTITLEMENTS ios/Runner.xcodeproj/project.pbxproj`.

- If the Runner target already has an entitlements file, add `aps-environment` to that file:
  ```sh
  /usr/libexec/PlistBuddy -c 'Add :aps-environment string development' ios/Runner/Runner.entitlements
  ```
  ("Entry Already Exists" means it is done.)
- If it has none, create the file and point the Runner target at it. Replace `<BUNDLE_ID>` with the
  app's bundle ID:
  ```sh
  /usr/libexec/PlistBuddy -c 'Add :aps-environment string development' ios/Runner/Runner.entitlements
  BUNDLE_ID='<BUNDLE_ID>' perl -pi -e 's/^(\s*)(PRODUCT_BUNDLE_IDENTIFIER = "?\Q$ENV{BUNDLE_ID}\E"?;)$/$1CODE_SIGN_ENTITLEMENTS = Runner\/Runner.entitlements;\n$1$2/' ios/Runner.xcodeproj/project.pbxproj
  grep -c 'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements' ios/Runner.xcodeproj/project.pbxproj
  ```
  The count must equal the number of Runner build configurations (3 without flavors). If it is 0, the
  bundle ID is set elsewhere: ask the human to add the **Push Notifications** capability in Xcode.

`development` is correct in the file: Xcode switches it to production when it exports the app for
TestFlight or the App Store.

**Background mode.** Check:
`/usr/libexec/PlistBuddy -c 'Print :UIBackgroundModes' ios/Runner/Info.plist`. If the list is missing
or has no `remote-notification`:

```sh
/usr/libexec/PlistBuddy -c 'Add :UIBackgroundModes array' ios/Runner/Info.plist 2>/dev/null
/usr/libexec/PlistBuddy -c 'Add :UIBackgroundModes: string remote-notification' ios/Runner/Info.plist
```

### iOS 4. AppDelegate

Check: `grep -n 'SinchPushPlugin' ios/Runner/AppDelegate.swift`. If both changes are there, skip.

For an unchanged Flutter `AppDelegate`, the result is:

```swift
import Flutter
import UIKit
import sinch_push

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    // After super, so that plugins registered later still get didFinishLaunching.
    SinchPushPlugin.start(self) { GeneratedPluginRegistrant.register(with: $0) }
    return ok
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // An engine that a background push started has its plugins already.
    if !engineBridge.pluginRegistry.hasPlugin("SinchPushPlugin") {
      GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    }
  }
}
```

**If `AppDelegate` already has code**, keep it and make only these changes:

1. Add `import sinch_push`.
2. In `didFinishLaunchingWithOptions`, call `SinchPushPlugin.start(self) { ... }` **after** the call to
   `super`, on every path that returns.
3. Put the `hasPlugin("SinchPushPlugin")` guard around the existing
   `GeneratedPluginRegistrant.register` line. Without it the app can stop with a duplicate plugin
   assertion after a background push. Other setup in that method (method channels, for example) stays
   outside the guard. If the app also registers plugins of its own there, move those lines inside the
   guard.
4. If `AppDelegate` overrides any of these methods, the override must call `super` for Sinch pushes,
   or the plugin never sees them:
   - `application(_:didRegisterForRemoteNotificationsWithDeviceToken:)`: always call `super`.
   - `application(_:didReceiveRemoteNotification:fetchCompletionHandler:)`,
     `userNotificationCenter(_:willPresent:withCompletionHandler:)` and
     `userNotificationCenter(_:didReceive:withCompletionHandler:)`: start with
     ```swift
     if SinchPushAppDelegate.isSinchPush(userInfo) {
       super.application(application, didReceiveRemoteNotification: userInfo,
                         fetchCompletionHandler: completionHandler)
       return
     }
     // existing code
     ```
     In the two notification center methods, get `userInfo` from
     `notification.request.content.userInfo` or
     `response.notification.request.content.userInfo`, and call the matching `super` method.

**If another object is the `UNUserNotificationCenter` delegate** (check:
`grep -rn 'UNUserNotificationCenter.current().delegate' ios/Runner`, and any push library set up in
native code) and it is not the `AppDelegate`, forward Sinch pushes from it:

```swift
import UserNotifications
import sinch_push

// In your existing UNUserNotificationCenterDelegate class. The class must be @MainActor, and on the
// conformance write @preconcurrency:
//   @MainActor final class MyDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate
func userNotificationCenter(
  _ center: UNUserNotificationCenter,
  willPresent notification: UNNotification,
  withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
) {
  if SinchPushAppDelegate.isSinchPush(notification.request.content.userInfo) {
    SinchPushAppDelegate.shared.userNotificationCenter(
      center, willPresent: notification, withCompletionHandler: completionHandler)
    return
  }
  completionHandler([])  // your existing code
}

func userNotificationCenter(
  _ center: UNUserNotificationCenter,
  didReceive response: UNNotificationResponse,
  withCompletionHandler completionHandler: @escaping () -> Void
) {
  if SinchPushAppDelegate.isSinchPush(response.notification.request.content.userInfo) {
    SinchPushAppDelegate.shared.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
    return
  }
  completionHandler()  // your existing code
}
```

`SinchPushAppDelegate` calls the completion handler only for Sinch pushes, so call it only for those.

**A push can start the app in the background**, and then `main()` runs without any UI. Do not assume
a window there. Channels set up only in `didInitializeImplicitFlutterEngine` do not exist yet. The
background handler needs a `FlutterViewController` created by the storyboard, as in the Flutter
template.

### iOS 5. Clear the badge

A Sinch push can set the app icon badge, and nothing clears it automatically. Unless the app already
manages its badge, clear it when the app becomes active. In `AppDelegate`, before `return ok`:

```swift
NotificationCenter.default.addObserver(
  forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
) { _ in
  UNUserNotificationCenter.current().setBadgeCount(0)
}
```

Add `import UserNotifications` at the top of the file.

### iOS 6. Environment

The config ID decides which APNs environment Sinch uses. A build you install from your computer
(`flutter run`, or Xcode, in any mode) is signed for development and needs the **sandbox** config ID.
TestFlight and App Store builds need the **production** one.

### iOS 7. Optional: Notification Service Extension

Delivery reports from the notification extension are **not available yet**. Add it only if the
customer wants to prepare for them. Skip it otherwise.

Check: `grep -c 'NotificationService.appex' ios/Runner.xcodeproj/project.pbxproj`.

1. Create `ios/NotificationService/NotificationService.swift`:
   ```swift
   import SinchPushSDKNotificationExtension
   import UserNotifications

   class NotificationService: UNNotificationServiceExtension {
     override func didReceive(
       _ request: UNNotificationRequest,
       withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
     ) {
       if let appGroup = Bundle.main.object(forInfoDictionaryKey: "SinchPushAppGroup") as? String {
         SinchPushNotificationExtension.didReceive(request, appGroup: appGroup)
       }
       contentHandler(request.content)
     }
   }
   ```
2. Create the extension's `Info.plist` and entitlements, and put the App Group into the app too.
   Replace `<APP_GROUP>` with the customer's value:
   ```sh
   P=ios/NotificationService/Info.plist
   pb() { /usr/libexec/PlistBuddy -c "$1" "$2" >/dev/null; }
   pb 'Add :CFBundleDevelopmentRegion string $(DEVELOPMENT_LANGUAGE)' $P
   pb 'Add :CFBundleDisplayName string NotificationService' $P
   pb 'Add :CFBundleExecutable string $(EXECUTABLE_NAME)' $P
   pb 'Add :CFBundleIdentifier string $(PRODUCT_BUNDLE_IDENTIFIER)' $P
   pb 'Add :CFBundleInfoDictionaryVersion string 6.0' $P
   pb 'Add :CFBundleName string $(PRODUCT_NAME)' $P
   pb 'Add :CFBundlePackageType string $(PRODUCT_BUNDLE_PACKAGE_TYPE)' $P
   pb 'Add :CFBundleShortVersionString string $(FLUTTER_BUILD_NAME)' $P
   pb 'Add :CFBundleVersion string $(FLUTTER_BUILD_NUMBER)' $P
   pb 'Add :SinchPushAppGroup string <APP_GROUP>' $P
   pb 'Add :NSExtension dict' $P
   pb 'Add :NSExtension:NSExtensionPointIdentifier string com.apple.usernotifications.service' $P
   pb 'Add :NSExtension:NSExtensionPrincipalClass string $(PRODUCT_MODULE_NAME).NotificationService' $P
   for f in ios/NotificationService/NotificationService.entitlements ios/Runner/Runner.entitlements; do
     pb 'Add :com.apple.security.application-groups array' $f
     pb 'Add :com.apple.security.application-groups: string <APP_GROUP>' $f
   done
   pb 'Add :SinchPushAppGroup string <APP_GROUP>' ios/Runner/Info.plist
   ```
3. Add the target. Run `flutter build ios --config-only --no-codesign` first, then save this as
   `add_nse.rb` outside the app and run `ruby /path/to/add_nse.rb` from the app root. It needs the
   `xcodeproj` gem (`gem install xcodeproj`; CocoaPods includes it).
   ```ruby
   require 'xcodeproj'
   project = Xcodeproj::Project.open('ios/Runner.xcodeproj')
   abort 'The target exists.' if project.targets.any? { |t| t.name == 'NotificationService' }
   runner = project.targets.find { |t| t.name == 'Runner' }
   bundle_id = runner.build_configurations.first.build_settings['PRODUCT_BUNDLE_IDENTIFIER']
   # Carries FLUTTER_BUILD_NAME and FLUTTER_BUILD_NUMBER.
   flutter = project.files.find { |f| f.path == 'Flutter/Generated.xcconfig' }

   ext = project.new_target(:app_extension, 'NotificationService', :ios, '16.0')
   group = project.main_group.new_group('NotificationService', 'NotificationService')
   ext.add_file_references([group.new_file('NotificationService.swift')])
   group.new_file('Info.plist')
   group.new_file('NotificationService.entitlements')
   runner.build_configurations.each do |config|
     ext.add_build_configuration(config.name, :release) unless ext.build_configurations.any? { |c| c.name == config.name }
   end
   ext.build_configurations.each do |config|
     app = runner.build_configurations.find { |c| c.name == config.name }
     config.base_configuration_reference = flutter
     id = app && app.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] || bundle_id
     config.build_settings.merge!(
       'PRODUCT_BUNDLE_IDENTIFIER' => "#{id}.NotificationService",
       'PRODUCT_NAME' => '$(TARGET_NAME)',
       'INFOPLIST_FILE' => 'NotificationService/Info.plist',
       'CODE_SIGN_ENTITLEMENTS' => 'NotificationService/NotificationService.entitlements',
       'CODE_SIGN_STYLE' => 'Automatic',
       'IPHONEOS_DEPLOYMENT_TARGET' => '16.0',
       'SWIFT_VERSION' => '5.0',
       'SKIP_INSTALL' => 'YES',
       'TARGETED_DEVICE_FAMILY' => '1,2'
     )
   end

   package = project.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
   package.repositoryURL = 'https://github.com/sinchlabs/sinch-push-ios-sdk.git'
   package.requirement = { 'kind' => 'exactVersion', 'version' => '1.3.2' }
   project.root_object.package_references << package
   product = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
   product.package = package
   product.product_name = 'SinchPushSDKNotificationExtension'
   ext.package_product_dependencies << product
   link = project.new(Xcodeproj::Project::Object::PBXBuildFile)
   link.product_ref = product
   # new_target links Foundation from a fixed SDK path; Swift links it anyway.
   ext.frameworks_build_phase.files_references.compact.each(&:remove_from_project)
   ext.frameworks_build_phase.clear
   ext.frameworks_build_phase.files << link

   runner.add_dependency(ext)
   embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
   embed.symbol_dst_subfolder_spec = :plug_ins
   embed.add_file_reference(ext.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
   # Above "Thin Binary", or Xcode reports a dependency cycle.
   thin = runner.build_phases.find { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
   runner.build_phases.move(embed, runner.build_phases.index(thin)) if thin
   project.save
   ```
   Without Ruby, ask the human to do it in Xcode: File > New > Target > Notification Service
   Extension, named `NotificationService`, iOS 16.0; add the package
   `https://github.com/sinchlabs/sinch-push-ios-sdk.git` (exact version 1.3.2) and its product
   `SinchPushSDKNotificationExtension` to that target only; keep **Embed Foundation Extensions** above
   **Thin Binary** in the Runner build phases.

Verify: after `flutter build ios --release --no-codesign`, `ls build/ios/iphoneos/Runner.app/PlugIns`
shows `NotificationService.appex`.

### Privacy

The plugin and the Sinch iOS SDK ship their own privacy manifests, so add nothing to the app's
`PrivacyInfo.xcprivacy` for them. The App Store privacy answers are still the customer's to give.

### iOS verification

```sh
flutter build ios --release --no-codesign
```

## Dart

### 1. A service and a background handler

Check: `grep -rn "package:sinch_push" lib`. If the app has no wiring yet, create
`lib/sinch_push_service.dart`. Replace the `<...>` values with the customer's, or read them the way
the app already reads its configuration.

```dart
import 'package:flutter/foundation.dart';
import 'package:sinch_push/sinch_push.dart';

const _config = SinchPushConfig(
  clientId: '<SINCH_CLIENT_ID>',
  projectId: '<SINCH_PROJECT_ID>',
  // On iOS the ID decides between sandbox and production APNs. For a release
  // build that you install yourself, pass --dart-define=SINCH_CONFIG_ID=...
  configId: String.fromEnvironment(
    'SINCH_CONFIG_ID',
    defaultValue: kDebugMode
        ? '<SINCH_CONFIG_ID_SANDBOX>'
        : '<SINCH_CONFIG_ID_PRODUCTION>',
  ),
  region: SinchRegion.eu1,
);

/// Runs for pushes that arrive while the app is not in the foreground. No UI, no
/// shared memory, and no SinchPush calls here. It may run twice for one message.
@pragma('vm:entry-point')
Future<void> handleSinchPush(SinchPushMessage message) async {
  debugPrint('Sinch push in the background: ${message.data}');
}

abstract final class SinchPushService {
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Call once, from main().
  static Future<void> start({
    required void Function(SinchPushMessage message) onMessage,
    required void Function(SinchPushMessage message) onTap,
  }) async {
    if (!isSupported) return;
    final push = SinchPush.instance;
    await push.onBackgroundMessage(handleSinchPush);
    await push.initialize(_config);
    // A push received while the app is open. The notification is already shown.
    push.onMessage.listen(onMessage);
    push.onMessageOpened.listen(onTap);
    // The tap that opened the app.
    final initial = await push.getInitialMessage();
    if (initial != null) onTap(initial);
  }

  /// Call after login and again on every app start. [digest] comes from your
  /// backend.
  static Future<void> signIn(String userId, String digest) async {
    if (!isSupported) return;
    await SinchPush.instance.setIdentity(
      SinchIdentity.selfSigned(userId: userId, digest: digest),
    );
  }

  /// Call on logout. After an app restart, call [signIn] for that user first.
  static Future<void> signOut() async {
    if (!isSupported) return;
    await SinchPush.instance.removeIdentity();
  }

  /// Call from a screen, at a moment that makes sense to the user. Android and iOS
  /// only: check [isSupported] first.
  static Future<SinchPermissionStatus> askPermission() =>
      SinchPush.instance.requestPermission();
}
```

For anonymous users, replace the identity in `signIn` with `const SinchIdentity.anonymous()` and drop
the parameters.

### 2. main()

Make `main` asynchronous and start the service. Keep the existing code.

```dart
import 'package:flutter/widgets.dart';

import 'sinch_push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SinchPushService.start(
      onMessage: (message) => debugPrint('Sinch push: ${message.data}'),
      onTap: (message) => debugPrint('Sinch push tapped: ${message.data}'),
    );
  } catch (error) {
    debugPrint('Sinch push could not start: $error');
  }
  runApp(const MyApp()); // your existing app
}
```

Replace the two callbacks with the app's navigation. A `SinchPushMessage` has `messageId`, `title` and
`body` (all `String?`) and `data` (`Map<String, String>`). Route on `data`, because on Android `title`
and `body` may be null on a tap.

`onTap` can run before `runApp`, so keep the target until the navigator exists. With named routes (the route
must be registered in `routes` or `onGenerateRoute`):

```dart
import 'package:flutter/widgets.dart';
import 'package:sinch_push/sinch_push.dart';

/// Pass it to MaterialApp(navigatorKey: ...).
final navigatorKey = GlobalKey<NavigatorState>();
String? _pendingRoute;

/// Use as onTap. The data key and the route are examples: use the app's own.
void openSinchPush(SinchPushMessage message) {
  final orderId = message.data['order_id'];
  if (orderId == null) return;
  _pendingRoute = '/orders/$orderId';
  openPendingRoute();
}

/// Also call this after the first frame, and after login if the target needs a signed-in user.
void openPendingRoute() {
  final navigator = navigatorKey.currentState;
  final route = _pendingRoute;
  if (navigator == null || route == null) return;
  _pendingRoute = null;
  navigator.pushNamed(route);
}
```

After `runApp`, add
`WidgetsBinding.instance.addPostFrameCallback((_) => openPendingRoute());`. If the target needs a
signed-in user, return early from `openPendingRoute` until there is one. An app with a router package
uses its router instead of the key.

### 3. Identity

`setIdentity` is kept in memory only. Call `SinchPushService.signIn` after login and on **every app
start** for a signed-in user. Do not await it before `runApp`: it waits for the network and gives up
only after 30 seconds. Success means that a token was issued; the device subscription follows on its
own.

Fetch the digest with the app's existing HTTP client. Ask the customer for the endpoint's
authentication and response format. The backend must take the user ID from the authenticated session,
not from a parameter, or anyone could get a digest for any user.

Every failure is a `SinchPushException` with a `code` (`SinchPushErrorCode`) and a `message`:

```dart
import 'package:flutter/foundation.dart';
import 'package:sinch_push/sinch_push.dart';

import 'sinch_push_service.dart';

Future<void> signInToPush(String userId, String digest) async {
  try {
    await SinchPushService.signIn(userId, digest);
  } on SinchPushException catch (error) {
    // identityFailed: network, IDs or digest. Retry later; do not log the user out.
    // identitySuperseded: a newer call replaced this one; nothing to do.
    debugPrint('Sinch push sign-in failed: ${error.code.name}: ${error.message}');
  }
}

/// Call on logout, while the app can still get a digest for [userId].
Future<void> signOutOfPush(
  String userId,
  Future<String> Function(String userId) fetchDigest,
) async {
  try {
    await SinchPushService.signOut();
  } on SinchPushException catch (error) {
    if (error.code != SinchPushErrorCode.identityNotSet &&
        error.code != SinchPushErrorCode.unsubscribeFailed) {
      rethrow;
    }
    // Not signed in since the app started, or an earlier user is still subscribed.
    await SinchPushService.signIn(userId, await fetchDigest(userId));
    await SinchPushService.signOut();
  }
}
```

`signOutOfPush` can still throw, for example offline. The device may then keep getting that user's
pushes, so remember the user ID and try again later.

When another user signs in without a `signOut` before, the SDK unsubscribes the previous user itself, as
soon as it has a network connection. Still call `signOut` on logout: until then the user gets pushes.

On logout, `signOut` throws `identityNotSet` if no `setIdentity` has succeeded since the app process
started. **After a restart, the user has to be signed in once more before `signOut`**, as above. On iOS
`signOut` can report success although the network request failed. `signOut` can also succeed after a
`signIn` that threw because it got no answer in time.

If `signOut` throws `unsubscribeFailed`, an earlier user may still be subscribed on this device. Call
`signIn` again, then `signOut`, and do not treat the user as unsubscribed until it succeeds.

### 4. Permission

Call `SinchPushService.askPermission()` from the UI, for example after login. It returns `granted`,
`denied` or `notDetermined` (iOS only). `SinchPush.instance.permissionStatus()` reads the status
without a prompt. On Android the request needs a visible screen, otherwise it throws `noActivity`.
While another permission prompt is open, `sinch_push` waits for it to close and then asks, unless the
user has just answered for notifications; the prompt may therefore appear again. If the app already
asks for notification permission, that is enough: do not ask a second time.

### Verify

```sh
# Prints nothing, unless a value is still missing. Plists store "<" as "&lt;".
grep -rnE '(<|&lt;)(SINCH_|APP_GROUP)' lib ios --include='*.dart' --include='*.plist' --include='*.entitlements'
flutter analyze
flutter build apk --release
flutter build ios --release --no-codesign
```

## With firebase_messaging

Both packages can be in one app. The Android and iOS steps above stay the same.

- **Android:** `firebase_messaging`'s `onMessage` and `onBackgroundMessage` also get Sinch messages.
  Ignore them at the start of each:
  ```dart
  if (message.data['owner'] == 'sinch') return;
  ```
- A tap on a Sinch notification goes to `sinch_push`, not to `onMessageOpenedApp`.
- A slow background handler of either package can delay the other one's next message on Android.
- One permission request is enough for both. Avoid asking from both at the same time: Android shows
  one prompt and cancels the other request.
- **iOS:** Sinch pushes do not reach `firebase_messaging`'s background handler or streams. Known
  limitation: for a Sinch push received in the background, the completion handler the system gave the
  app is never called, although the delivery work and the Dart handler run. iOS may then give the app
  less background time later.

## Test a push

**Local check on the iOS simulator** (shows that the app side works, proves nothing about delivery).
Run the app, initialize, allow notifications, then save this as `sinch.apns`:

```json
{
  "aps": { "alert": { "title": "Test", "body": "Local test" } },
  "owner": "sinch",
  "sinch.push.message_id": "local-test-1"
}
```

```sh
xcrun simctl push booted <BUNDLE_ID> sinch.apns
```

With the app in the foreground you get a banner and `onMessage`; tap a second one (change the message
ID) with the app in the background to get `onMessageOpened`.

**Real push**, on a physical device: sign the user in, allow notifications, and send a message to that
user **through the Sinch Conversation API**, the way the customer's backend does it. If you send pushes
any other way, the push metadata must contain `"owner": "sinch"`, otherwise the app does not treat
the push as a Sinch push. Do not guess the request format: take it from the customer or from
<https://developers.sinch.com/docs/conversation/>.

| App state | Expected |
| --- | --- |
| Foreground | one notification, one `onMessage` |
| Background | one notification, the background handler runs once |
| Tap, app in the background | one `onMessageOpened` |
| Tap, app not running | `getInitialMessage` returns it once |

On Android, tap a single notification. When there are several, Android may group them, and a tap on the
collapsed group only opens the app, without a message.

Android logs: `adb logcat -s SinchPush flutter`.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `SinchPushException(notInitialized)` | Await `initialize` before the other calls. |
| `platform: SinchPushPlugin.start was not called in the AppDelegate` | [iOS 4](#ios-4-appdelegate). |
| `identityFailed` | Network, client/project/config ID, region, or a digest that is not the lowercase hex HMAC-SHA512 of exactly that user ID. |
| `identityNotSet` on logout | Sign in again first (the app restarted). |
| `identityFailed` with `UNAVAILABLE`, only on Android 7.0 | [Android 5](#android-5-only-for-android-70-api-24). |
| `unsubscribeFailed` on logout | An earlier user may still be subscribed. Set the identity again, then remove it. |
| `MissingPluginException` | Stop the app and rebuild; hot restart does not load native code. |
| Gradle: `File google-services.json is missing` or `No matching client found` | [Android 1](#android-1-firebase). |
| Gradle: `Module was compiled with an incompatible version of Kotlin` | Kotlin 2.3 or later. |
| Gradle: `Could not find com.sinch.push.sdk:sinch-push-sdk` | [Android 2](#android-2-kotlin-and-the-sinch-maven-repository); check access to `raw.githubusercontent.com`. |
| iOS: `Cycle inside Runner` after adding the extension | Move **Embed Foundation Extensions** above **Thin Binary**. |
| iOS: crash with a duplicate plugin key after a background push | The `hasPlugin` guard is missing. |
| iOS: simulator or device build fails on `requires minimum platform version 16.0` | [iOS 2](#ios-2-deployment-target). |
| No push arrives | `setIdentity` succeeded? Permission granted? FCM and APNs credentials registered in Sinch? Sandbox or production config ID? Sent through the Conversation API or with `owner: "sinch"`? Android app force-stopped? |
| A push shows but the app reports nothing | The push has no `owner: "sinch"`. |
| Tapping an Android notification does nothing | Another component handles the `SinchChat` action. |
| The background handler does not run | See [Limitations](#limitations); register it in `main()` on every start, as a top-level function with `@pragma('vm:entry-point')`. |

## Limitations

Background handler:

- It is best effort: the system decides whether the app wakes. There is no retry and no replay. Sync
  what matters when the app opens.
- Android gives it about 8 seconds, iOS 25 seconds including the start of the app.
- A slow handler on Android delays the whole **next** push, including its notification. Finish within a
  few seconds. The current notification is not delayed.
- It does not run after a force-quit (iOS) or force-stop (Android).
- Android runs it in a separate isolate. iOS may run `main()` without UI first.
- A visible message reaches it at most once; a data-only message may repeat.
- With `AUTO_FCM` set to `false`, it gets only what the app forwards.
- On iOS the registration is dropped after three background launches in a row that do not register a
  handler. The next registration in `main()` restores it.
- On iOS, if another plugin has already started a background engine in the same process, the handler
  does not run for that push. The notification is not affected.

Messages and reports:

- On Android a tap may have no `title` and `body`. Use `data`.
- Android delivery reports for pushes received in the background may be sent only when the app is next
  opened.
- On iOS, delivery reports from the notification extension are not available yet. Reports depend on
  the system running the app, so treat them as incomplete.
- With `firebase_messaging` on iOS, see [above](#with-firebase_messaging).
- Before the first listener of `onMessage`, the newest 50 messages are kept for it. After that,
  messages that arrive while nothing listens are dropped.
- The plugin shows the notification itself, if the app has the permission and the message has a title
  or body. Do not show a second one for `onMessage`.

Builds:

- Gradle's `FAIL_ON_PROJECT_REPOS` is not supported, because Flutter's own Gradle plugin does not work
  with it.
- On iOS, a CocoaPods plugin that brings the `SwiftProtobuf` pod puts a second copy of SwiftProtobuf in
  the app. With `use_frameworks! :linkage => :static` the app does not link (`duplicate symbols`). With
  the default `use_frameworks!` it builds, but Xcode's log may show classes "implemented in both".

Not supported: end-to-end encrypted push, in-app messages, CocoaPods for this package,
iOS older than 16.0, Android older than 7.0.

Not yet verified:

- iOS: delivery through APNs. Checked only with pushes injected into the Simulator. <!-- unverified -->
- Android: any physical device, vendor battery restrictions and token rotation. Delivery through FCM was checked on emulators with Android 7.0 and 16. <!-- unverified -->
- Android: the look of the notification's small icon. If it shows as a blank square, the app icon is the cause. <!-- unverified -->
- iOS: that a push wakes a backgrounded or terminated app and runs the background handler. <!-- unverified -->
- iOS: the tap that launches a release build, force-quit, locked device and Low Power Mode. <!-- unverified -->
- Delivery reports arriving at Sinch. <!-- unverified -->
- A successful Firestore read in an app that also uses `cloud_firestore`; checked only up to the backend refusing a dummy project. <!-- unverified -->
- iOS at runtime together with `cloud_firestore` or the `SwiftProtobuf` pod. <!-- unverified -->
- Running an app built with `android.builtInKotlin=true`; the build was checked. <!-- unverified -->
- Xcode 16.3 and Flutter 3.44.0, the stated minimums. Builds were checked with Xcode 27 and Flutter 3.44.9 and 3.50. <!-- unverified -->

## Steps only a human can do

- Register the Firebase (FCM) credentials and the APNs key in the Sinch project.
- Provide the backend endpoint that returns a user's digest. The signing secret stays there.
- In Xcode, choose the team under **Signing & Capabilities** and resolve provisioning, for the
  `NotificationService` target too if you added the extension. Confirm that
  **Push Notifications**, **Background Modes > Remote notifications** and, with the extension, **App
  Groups** are listed.
- Answer the App Store privacy questions (and Google Play's data safety form) for the app.
- Send test pushes and check them on a physical Android phone and a physical iPhone.

## Final checklist

- [ ] No signing secret or invented ID in the app. Every remaining `<PLACEHOLDER>` is in your report.
- [ ] `flutter analyze` reports nothing that was not there before; Android release and iOS builds pass.
- [ ] Android: `google-services.json` in place and the Gradle plugin applied.
- [ ] iOS: entitlement, background mode, deployment target 16.0, `start` after `super`, registrant
      guard.
- [ ] Existing push code still in place, and Sinch messages ignored by it.
- [ ] Dart: background handler registered in `main()`, `initialize` once, identity on every start,
      `removeIdentity` on logout, permission asked from the UI, taps handled.
- [ ] The open human steps are reported to the customer.
