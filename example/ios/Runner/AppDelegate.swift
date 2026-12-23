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
