import ARKit
import AVFoundation
import Flutter
import SceneKit
import UIKit

/// The Measure tool's ARKit platform view.
///
/// Counterpart of `MeasureArView.kt`, speaking the identical per-view
/// method channel so `ArkitNativeMeasureBackend` and `ArcoreMeasureBackend`
/// are the same client with two transports. It replaces arkit_plugin for
/// this feature, which could not reach LiDAR at all: no scene
/// reconstruction, no mesh anchors, no `ARRaycastQuery`.
final class MeasureArView: NSObject, FlutterPlatformView, ARSessionDelegate {
    private let sceneView = ARSCNView()
    private let channel: FlutterMethodChannel
    private let scene: MeasureScene
    private let depthSampler = MeasureDepthSampler()

    private var started = false
    private var lidarEnabled = true
    private var originAnchor: ARAnchor?
    private var lastTrackingState: String?

    /// Whether this device can reconstruct a mesh at all. Fixed hardware
    /// capability - every non-Pro iPhone answers false.
    private var lidarSupported: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    /// Whether mesh + depth are actually running right now.
    private var lidarActive: Bool { lidarSupported && lidarEnabled }

    init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(
            name: "\(MeasureArModule.viewType)_\(viewId)",
            binaryMessenger: messenger
        )
        let root = SCNNode()
        sceneView.scene.rootNode.addChildNode(root)
        scene = MeasureScene(root: root)
        super.init()

        sceneView.frame = frame
        sceneView.session.delegate = self
        sceneView.automaticallyUpdatesLighting = false
        sceneView.rendersCameraGrain = false
        // Nothing in the measure scene is lit - every material is
        // `.constant` - so the default lighting rig is pure cost.
        sceneView.autoenablesDefaultLighting = false

        channel.setMethodCallHandler { [weak self] call, result in
            self?.onMethodCall(call, result: result)
        }
    }

    func view() -> UIView { sceneView }

    // MARK: - Channel

    private func onMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "start":
            start()
            result(nil)
        case "getCameraPose":
            result(cameraPose())
        case "hitTestCenter":
            result(hitTestCenter())
        case "setLidarEnabled":
            lidarEnabled = args["enabled"] as? Bool ?? true
            applyConfiguration()
            if !lidarActive { depthSampler.reset() }
            sendLidarState()
            result(lidarActive)
        case "drainGroundSamples":
            // Packed rather than a Swift array: a plain [Double] crosses the
            // standard codec as a boxed number per component, and a drain
            // carries hundreds of them every tick.
            if lidarActive {
                let flat = depthSampler.drain()
                result(FlutterStandardTypedData(
                    float64: flat.withUnsafeBufferPointer { Data(buffer: $0) }
                ))
            } else {
                result(nil)
            }
        case "setOriginAnchor":
            result(setOriginAnchor(args["position"] as? [Double]))
        case "getOriginAnchor":
            result(originAnchorPosition())
        case "clearOriginAnchor":
            clearOriginAnchor()
            result(nil)
        case "addNode":
            scene.addNode(
                name: args["name"] as? String ?? "",
                geometry: args["geometry"] as? [String: Any],
                parent: args["parent"] as? String,
                position: args["position"] as? [Double],
                transform: args["transform"] as? [Double],
                hidden: args["hidden"] as? Bool ?? false
            )
            result(nil)
        case "setPosition":
            scene.setPosition(
                name: args["name"] as? String ?? "",
                position: args["position"] as? [Double] ?? []
            )
            result(nil)
        case "setTransform":
            scene.setTransform(
                name: args["name"] as? String ?? "",
                transform: args["transform"] as? [Double] ?? []
            )
            result(nil)
        case "setHidden":
            scene.setHidden(
                name: args["name"] as? String ?? "",
                hidden: args["hidden"] as? Bool ?? false
            )
            result(nil)
        case "setMaterial":
            scene.setMaterial(
                name: args["name"] as? String ?? "",
                argb: args["color"] as? Int ?? 0,
                alpha: args["alpha"] as? Double ?? 1
            )
            result(nil)
        case "updateNodes":
            for update in args["updates"] as? [[String: Any]] ?? [] {
                scene.updateNode(
                    name: update["name"] as? String ?? "",
                    position: update["position"] as? [Double],
                    transform: update["transform"] as? [Double],
                    argb: update["color"] as? Int,
                    alpha: update["alpha"] as? Double,
                    hidden: update["hidden"] as? Bool
                )
            }
            result(nil)
        case "removeNode":
            scene.removeNode(name: args["name"] as? String ?? "")
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Session

    /// Dart calls `start` only after installing its handler, so no event
    /// fired here can be dropped.
    private func start() {
        guard !started else { return }
        started = true
        guard ARWorldTrackingConfiguration.isSupported else {
            channel.invokeMethod("onSessionFailed", arguments: ["reason": "deviceIncompatible"])
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if granted {
                        self.run()
                    } else {
                        self.channel.invokeMethod(
                            "onSessionFailed", arguments: ["reason": "cameraPermission"]
                        )
                    }
                }
            }
        default:
            channel.invokeMethod("onSessionFailed", arguments: ["reason": "cameraPermission"])
        }
    }

    private func run() {
        applyConfiguration()
        channel.invokeMethod(
            "onReady",
            arguments: ["lidarSupported": lidarSupported, "lidarActive": lidarActive]
        )
    }

    private func configuration() -> ARWorldTrackingConfiguration {
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal]
        configuration.worldAlignment = .gravity
        configuration.environmentTexturing = .none
        configuration.isLightEstimationEnabled = false
        if lidarActive {
            // Mesh is the raycast target; the depth map is what the sampler
            // measures ground from. They are not redundant - the mesh is
            // voxel-smoothed and lags, the depth map is per-frame truth.
            configuration.sceneReconstruction = .mesh
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                configuration.frameSemantics.insert(.sceneDepth)
            }
        }
        return configuration
    }

    /// Reconfigures in place. The empty option set is load-bearing:
    /// `.resetTracking` would discard the world map and the origin anchor,
    /// so flipping LiDAR mid-session would silently destroy a calibration.
    private func applyConfiguration() {
        sceneView.session.run(configuration(), options: [])
    }

    private func sendLidarState() {
        channel.invokeMethod(
            "onLidarChanged",
            arguments: ["lidarSupported": lidarSupported, "lidarActive": lidarActive]
        )
    }

    // MARK: - Queries

    /// The display-oriented pose, not `frame.camera.transform`. The seam
    /// documents a camera whose local +Y is the top of the display, which is
    /// the point-of-view node's convention; the raw camera transform is
    /// fixed to the sensor and would rotate every reading in landscape.
    private func cameraPose() -> [Double]? {
        guard let pointOfView = sceneView.pointOfView else { return nil }
        return MeasureScene.encode(matrix: pointOfView.simdWorldTransform)
    }

    private func hitTestCenter() -> [[String: Any]] {
        guard let frame = sceneView.session.currentFrame,
              frame.camera.trackingState.isUsable
        else { return [] }

        let center = CGPoint(x: sceneView.bounds.midX, y: sceneView.bounds.midY)
        guard center.x > 0, center.y > 0 else { return [] }
        let cameraPosition = frame.camera.transform.columns.3
        let eye = SIMD3<Float>(cameraPosition.x, cameraPosition.y, cameraPosition.z)

        var hits: [[String: Any]] = []

        func append(_ result: ARRaycastResult, kind: String) {
            let translation = result.worldTransform.columns.3
            let position = SIMD3<Float>(translation.x, translation.y, translation.z)
            // A raycast result's local +Y is the surface normal.
            let normal = result.worldTransform.columns.1
            var hit: [String: Any] = [
                "kind": kind,
                "position": [Double(position.x), Double(position.y), Double(position.z)],
                "distance": Double(simd_distance(eye, position)),
            ]
            if let planeAnchor = result.anchor as? ARPlaneAnchor {
                hit["planeId"] = planeAnchor.identifier.uuidString
                // Preserve the existing contract: a flat 1.0 only for
                // genuinely horizontal planes, never asserted for anything
                // whose orientation we did not establish.
                hit["normalUp"] = planeAnchor.alignment == .horizontal ? 1.0 : Double(normal.y)
            } else {
                hit["normalUp"] = Double(normal.y)
            }
            hits.append(hit)
        }

        // Ranked most to least trustworthy, matching MeasureArHitKind's own
        // ordering; the Dart side re-ranks for its own purposes.
        if let query = sceneView.raycastQuery(
            from: center, allowing: .existingPlaneGeometry, alignment: .horizontal
        ), let first = sceneView.session.raycast(query).first {
            append(first, kind: "planeGeometry")
        }
        if let query = sceneView.raycastQuery(
            from: center, allowing: .estimatedPlane, alignment: .any
        ), let first = sceneView.session.raycast(query).first {
            // With scene reconstruction running, an estimated-plane raycast
            // resolves against the reconstructed mesh - real measured
            // surface with no plane anchor, but voxel-smoothed and lagging
            // the camera, so it is `mesh` and not `depth`. Raw per-frame
            // depth reaches Dart only through `MeasureDepthSampler`, and
            // only that may lock a cell's height. Without the mesh the same
            // query is a feature-point fit, which is weaker still. ARKit
            // does not distinguish the two in the result, so the
            // configuration is what tells us which we got.
            append(first, kind: lidarActive ? "mesh" : "estimated")
        }
        if let query = sceneView.raycastQuery(
            from: center, allowing: .existingPlaneInfinite, alignment: .horizontal
        ), let first = sceneView.session.raycast(query).first {
            append(first, kind: "planeInfinite")
        }
        // Bare tracked points on terrain ARKit will never fit a surface
        // to. `ARRaycastQuery` has no feature-point target at all, so the
        // legacy hit test is the only way to reach them, and the Dart
        // session's isolated feature-point fallback is unreachable without
        // it. Reported alongside the raycasts rather than only when they
        // all miss: an infinite-plane result is the plane's mathematical
        // extension over ground nobody has looked at, and a plane-geometry
        // result is a surface laid across the top of the grass - both make
        // the list non-empty while being exactly the readings the fallback
        // exists to get underneath. Ranking is Dart's job; this side just
        // reports everything it can see.
        if let featurePoint = featurePointHit(at: center) {
            let translation = featurePoint.worldTransform.columns.3
            let position = SIMD3<Float>(translation.x, translation.y, translation.z)
            // A feature point carries no surface orientation; omitting
            // `normalUp` is how the seam says "unknown", which is honest
            // where asserting horizontal would not be.
            hits.append([
                "kind": "featurePoint",
                "position": [Double(position.x), Double(position.y), Double(position.z)],
                "distance": Double(simd_distance(eye, position)),
            ])
        }
        return hits
    }

    /// Deprecated on purpose: `hitTest(_:types:)` is the only API that
    /// still returns feature points - `ARRaycastQuery` dropped the target
    /// without a replacement. Marking the wrapper deprecated confines the
    /// warning to this one declaration.
    @available(iOS, deprecated: 14.0, message: "Feature points have no ARRaycastQuery equivalent.")
    private func featurePointHit(at point: CGPoint) -> ARHitTestResult? {
        sceneView.hitTest(point, types: .featurePoint).first
    }

    private func setOriginAnchor(_ position: [Double]?) -> [Double]? {
        guard let position, position.count == 3 else { return nil }
        if let originAnchor { sceneView.session.remove(anchor: originAnchor) }
        var transform = matrix_identity_float4x4
        transform.columns.3 = SIMD4<Float>(
            Float(position[0]), Float(position[1]), Float(position[2]), 1
        )
        let anchor = ARAnchor(name: "measure_origin", transform: transform)
        sceneView.session.add(anchor: anchor)
        originAnchor = anchor
        return position
    }

    private func originAnchorPosition() -> [Double]? {
        guard let originAnchor,
              let tracked = sceneView.session.currentFrame?.anchors.first(where: {
                  $0.identifier == originAnchor.identifier
              })
        else { return nil }
        let t = tracked.transform.columns.3
        return [Double(t.x), Double(t.y), Double(t.z)]
    }

    private func clearOriginAnchor() {
        if let originAnchor { sceneView.session.remove(anchor: originAnchor) }
        originAnchor = nil
    }

    // MARK: - ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if lidarActive {
            if frame.camera.trackingState.isUsable {
                depthSampler.ingest(frame: frame)
            } else {
                // Depth pixels are unprojected through the camera's world
                // pose, so a sample taken while tracking is limited lands
                // wherever the drifting pose said the phone was. Dart only
                // drains during normal tracking, which would otherwise just
                // delay those samples until they can do damage rather than
                // prevent it - so drop everything pending as well.
                depthSampler.reset()
            }
        }
        publishTrackingState(frame.camera.trackingState)
    }

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        publishPlanes(anchors)
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        publishPlanes(anchors)
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        for anchor in anchors where anchor is ARPlaneAnchor {
            channel.invokeMethod(
                "onPlaneRemoved", arguments: ["id": anchor.identifier.uuidString]
            )
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        let reason = (error as? ARError)?.code == .cameraUnauthorized
            ? "cameraPermission" : "deviceIncompatible"
        channel.invokeMethod("onSessionFailed", arguments: ["reason": reason])
    }

    private func publishPlanes(_ anchors: [ARAnchor]) {
        for case let plane as ARPlaneAnchor in anchors where plane.alignment == .horizontal {
            let center = plane.transform * SIMD4<Float>(plane.center, 1)
            let extent: Float
            if #available(iOS 16.0, *) {
                extent = max(plane.planeExtent.width, plane.planeExtent.height)
            } else {
                extent = max(plane.extent.x, plane.extent.z)
            }
            channel.invokeMethod("onPlaneChanged", arguments: [
                "id": plane.identifier.uuidString,
                "center": [Double(center.x), Double(center.y), Double(center.z)],
                "extent": Double(extent),
                "transform": MeasureScene.encode(matrix: plane.transform),
            ])
        }
    }

    private func publishTrackingState(_ state: ARCamera.TrackingState) {
        let name: String
        switch state {
        case .normal: name = "normal"
        case .limited: name = "limited"
        case .notAvailable: name = "notAvailable"
        }
        guard name != lastTrackingState else { return }
        lastTrackingState = name
        channel.invokeMethod("onTrackingChanged", arguments: ["state": name])
    }

    deinit {
        sceneView.session.pause()
        channel.setMethodCallHandler(nil)
    }
}

private extension ARCamera.TrackingState {
    var isUsable: Bool {
        if case .normal = self { return true }
        return false
    }
}
