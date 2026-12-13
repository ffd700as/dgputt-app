import ARKit
import SceneKit

/// Name-addressed `SCNNode` registry for the Measure scene.
///
/// This is the iOS counterpart of `MeasureScene.kt`, and far smaller than
/// it: Android had to hand-roll a scene graph, world-transform resolution
/// and CPU-rasterised text on top of GLES2, where SceneKit already provides
/// all three. What remains is the mapping from the wire shapes in
/// `lib/services/measure_ar_codec.dart` onto SceneKit types.
final class MeasureScene {
    private let root: SCNNode
    private var nodes: [String: SCNNode] = [:]

    init(root: SCNNode) {
        self.root = root
    }

    // MARK: - Mutation

    func addNode(
        name: String,
        geometry: [String: Any]?,
        parent: String?,
        position: [Double]?,
        transform: [Double]?,
        hidden: Bool
    ) {
        // A re-add of a live name would orphan the old subtree, so treat it
        // as a replacement rather than leaking the previous node.
        removeNode(name: name)

        let node = SCNNode()
        node.name = name
        if let geometry, let built = Self.buildGeometry(geometry) {
            node.geometry = built
        }
        if let transform, transform.count == 16 {
            node.simdTransform = Self.matrix(from: transform)
        } else if let position, position.count == 3 {
            node.simdPosition = SIMD3<Float>(
                Float(position[0]), Float(position[1]), Float(position[2])
            )
        }
        node.isHidden = hidden

        let parentNode = parent.flatMap { nodes[$0] } ?? root
        parentNode.addChildNode(node)
        nodes[name] = node
    }

    func setPosition(name: String, position: [Double]) {
        guard let node = nodes[name], position.count == 3 else { return }
        node.simdPosition = SIMD3<Float>(
            Float(position[0]), Float(position[1]), Float(position[2])
        )
    }

    func setTransform(name: String, transform: [Double]) {
        guard let node = nodes[name], transform.count == 16 else { return }
        node.simdTransform = Self.matrix(from: transform)
    }

    func setHidden(name: String, hidden: Bool) {
        nodes[name]?.isHidden = hidden
    }

    func setMaterial(name: String, argb: Int, alpha: Double) {
        guard let geometry = nodes[name]?.geometry else { return }
        geometry.materials = [Self.material(argb: argb, alpha: alpha)]
    }

    /// Applies whichever fields one batched update carried, mirroring the
    /// seam's `MeasureArNodeUpdate`: an absent field leaves the node alone.
    /// A transform carries a whole pose, so it wins over a position.
    func updateNode(
        name: String,
        position: [Double]?,
        transform: [Double]?,
        argb: Int?,
        alpha: Double?,
        hidden: Bool?
    ) {
        guard let node = nodes[name] else { return }
        if let transform, transform.count == 16 {
            node.simdTransform = Self.matrix(from: transform)
        } else if let position, position.count == 3 {
            node.simdPosition = SIMD3<Float>(
                Float(position[0]), Float(position[1]), Float(position[2])
            )
        }
        if let argb, let alpha, let geometry = node.geometry {
            geometry.materials = [Self.material(argb: argb, alpha: alpha)]
        }
        if let hidden { node.isHidden = hidden }
    }

    /// Removes a node and its whole subtree, matching the seam's contract.
    /// SceneKit detaches the subtree for us; the registry has to be pruned
    /// by hand or later re-adds would collide with dead names.
    func removeNode(name: String) {
        guard let node = nodes[name] else { return }
        forEachName(in: node) { nodes.removeValue(forKey: $0) }
        node.removeFromParentNode()
    }

    func removeAll() {
        for node in nodes.values { node.removeFromParentNode() }
        nodes.removeAll()
    }

    private func forEachName(in node: SCNNode, _ body: (String) -> Void) {
        if let name = node.name { body(name) }
        for child in node.childNodes { forEachName(in: child, body) }
    }

    // MARK: - Wire shapes

    /// 16 column-major doubles, the layout of Dart's `Matrix4.storage`.
    /// `simd_float4x4`'s four-vector initialiser also takes columns, so the
    /// run maps across without transposition.
    static func matrix(from values: [Double]) -> simd_float4x4 {
        let f = values.map { Float($0) }
        return simd_float4x4(
            SIMD4<Float>(f[0], f[1], f[2], f[3]),
            SIMD4<Float>(f[4], f[5], f[6], f[7]),
            SIMD4<Float>(f[8], f[9], f[10], f[11]),
            SIMD4<Float>(f[12], f[13], f[14], f[15])
        )
    }

    static func encode(matrix: simd_float4x4) -> [Double] {
        let c = (matrix.columns.0, matrix.columns.1, matrix.columns.2, matrix.columns.3)
        return [
            Double(c.0.x), Double(c.0.y), Double(c.0.z), Double(c.0.w),
            Double(c.1.x), Double(c.1.y), Double(c.1.z), Double(c.1.w),
            Double(c.2.x), Double(c.2.y), Double(c.2.z), Double(c.2.w),
            Double(c.3.x), Double(c.3.y), Double(c.3.z), Double(c.3.w),
        ]
    }

    /// Unlit and double-sided, matching what the arkit_plugin backend built
    /// and what the Android renderer imitates. SceneKit multiplies the
    /// colour's own alpha by `transparency`, which reproduces the combined
    /// factor the Kotlin side computes by hand.
    static func material(argb: Int, alpha: Double) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color(argb: argb)
        material.lightingModel = .constant
        material.isDoubleSided = true
        material.transparency = CGFloat(alpha)
        material.writesToDepthBuffer = true
        return material
    }

    static func color(argb: Int) -> UIColor {
        UIColor(
            red: CGFloat((argb >> 16) & 0xFF) / 255.0,
            green: CGFloat((argb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(argb & 0xFF) / 255.0,
            alpha: CGFloat((argb >> 24) & 0xFF) / 255.0
        )
    }

    static func buildGeometry(_ map: [String: Any]) -> SCNGeometry? {
        let argb = map["color"] as? Int ?? 0
        let alpha = map["alpha"] as? Double ?? 1.0
        let geometry: SCNGeometry?
        switch map["type"] as? String {
        case "box":
            geometry = SCNBox(
                width: cg(map["width"]),
                height: cg(map["height"]),
                length: cg(map["length"]),
                chamferRadius: 0
            )
        case "cylinder":
            geometry = SCNCylinder(radius: cg(map["radius"]), height: cg(map["height"]))
        case "tube":
            geometry = SCNTube(
                innerRadius: cg(map["innerRadius"]),
                outerRadius: cg(map["outerRadius"]),
                height: cg(map["height"])
            )
        case "text":
            // Flat text: the scene lays captions on the ground, so any
            // extrusion would z-fight with the disc under them.
            let text = SCNText(string: map["text"] as? String ?? "", extrusionDepth: 0)
            text.flatness = 0.1
            geometry = text
        default:
            geometry = nil
        }
        geometry?.materials = [material(argb: argb, alpha: alpha)]
        return geometry
    }

    private static func cg(_ value: Any?) -> CGFloat {
        CGFloat(value as? Double ?? 0)
    }
}
