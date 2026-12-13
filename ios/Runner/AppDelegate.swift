import UIKit
import Flutter
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Set up method channel for badge management
    let registrar = engineBridge.applicationRegistrar
    let badgeChannel = FlutterMethodChannel(name: "com.dgputt/badge", binaryMessenger: registrar.messenger())

    badgeChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
      if call.method == "clearBadge" {
        UIApplication.shared.applicationIconBadgeNumber = 0
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    // The Google Maps SDK key is handed over from Dart rather than hardcoded
    // here, because it lives in the gitignored lib/config/secrets.dart. Dart
    // calls this before pushing the map picker, which is well before any
    // GMSMapView exists.
    let mapsChannel = FlutterMethodChannel(name: "com.dgputt/maps", binaryMessenger: registrar.messenger())

    mapsChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
      if call.method == "provideApiKey" {
        guard let args = call.arguments as? [String: Any],
              let apiKey = args["apiKey"] as? String,
              !apiKey.isEmpty else {
          result(FlutterError(code: "missing-key",
                              message: "No apiKey supplied to provideApiKey",
                              details: nil))
          return
        }
        GMSServices.provideAPIKey(apiKey)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    // The Measure tool owns its own ARKit platform view and support
    // channel; see ios/Runner/Measure/. It needs a plugin registrar rather
    // than the application one, because only that can register a platform
    // view factory.
    if let measureRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "MeasureArModule") {
      MeasureArModule.register(with: measureRegistrar)
    }
  }
}
