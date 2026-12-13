import ARKit
import Flutter
import UIKit

/// Registration and the app-global support channel for the Measure tool.
/// Counterpart of `MeasureArModule.kt`.
enum MeasureArModule {
    /// Shared with `ArkitNativeMeasureBackend._viewType` and, deliberately,
    /// with the Android view type: the two platforms speak one protocol.
    static let viewType = "com.dgputt/measure_ar_view"

    static let supportChannelName = "com.dgputt/measure"

    private static var supportChannel: FlutterMethodChannel?

    static func register(with registrar: FlutterPluginRegistrar) {
        registrar.register(
            MeasureArViewFactory(messenger: registrar.messenger()),
            withId: viewType
        )

        let channel = FlutterMethodChannel(
            name: supportChannelName,
            binaryMessenger: registrar.messenger()
        )
        supportChannel = channel
        channel.setMethodCallHandler { call, result in
            switch call.method {
            case "isARSupported":
                result(ARWorldTrackingConfiguration.isSupported)
            case "isLidarSupported":
                result(ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh))
            case "openAppSettings":
                // Android-only in practice; answered rather than left to
                // throw, since the Dart caller swallows failures and would
                // otherwise hide a real error here.
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }
}

final class MeasureArViewFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments _: Any?
    ) -> FlutterPlatformView {
        MeasureArView(frame: frame, viewId: viewId, messenger: messenger)
    }
}
