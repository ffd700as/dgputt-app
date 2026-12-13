import ARKit
import simd

/// Reduces `ARFrame.sceneDepth` into a compact run of world-space ground
/// points for the Dart observation grid.
///
/// The raw map is 256x192 - roughly 49k measurements per frame, against a
/// Dart sampler that historically consumed one raycast every 160 ms. All of
/// the reduction happens here so the method channel only ever carries the
/// survivors.
///
/// Why the depth map rather than the reconstructed mesh: `ARMeshAnchor`
/// geometry is voxel-smoothed at roughly 4 cm and lags the camera, which is
/// exactly the "confidently wrong, agrees to the millimetre" failure the
/// observation grid bars fitted planes for. The depth map is the per-frame
/// measurement. The mesh is still worth having - it is what the raycasts in
/// `MeasureArView` target - but it is not what we measure ground with.
final class MeasureDepthSampler {
    /// Reduction lattice, deliberately matched to the observation grid's
    /// `nearCenterRadiusMeters` of 0.25 m. Only readings within that radius
    /// of a 1 m cell's centre may lock its height, so a coarser reduction
    /// would emit points that mostly miss the near-centre disc and could
    /// never commit a height at all.
    private static let latticeMeters: Float = 0.25

    /// LiDAR is specified to about 5 m; beyond that the return is noise.
    private static let maxRangeMeters: Float = 5.0

    /// Pixel step. Every 4th pixel in each axis is ~3k candidate points per
    /// frame, which is far more than the lattice can keep and cheap to walk.
    private static let pixelStride = 4

    /// Ground must face up. Same cos(75°) bar the Android renderer uses, and
    /// for the same reason: it rejects walls, trunks and the basket pole
    /// while leaving real slope filtering to the Dart grid.
    private static let minNormalUp: Float = 0.25881904

    /// Ingest ceiling. The Dart side drains on its sampling stride; taking
    /// every frame would burn battery re-measuring ground that has not moved.
    private static let minIngestInterval: TimeInterval = 0.1

    private struct Cell: Hashable {
        let x: Int32
        let z: Int32
    }

    private let lock = NSLock()
    private var pending: [Cell: SIMD3<Float>] = [:]
    private var lastIngest: TimeInterval = 0

    // MARK: - Ingest

    func ingest(frame: ARFrame) {
        let now = CACurrentMediaTime()
        guard now - lastIngest >= Self.minIngestInterval else { return }
        guard let sceneDepth = frame.sceneDepth else { return }
        lastIngest = now

        let depthMap = sceneDepth.depthMap
        let confidenceMap = sceneDepth.confidenceMap

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }
        if let confidenceMap {
            CVPixelBufferLockBaseAddress(confidenceMap, .readOnly)
        }
        defer {
            if let confidenceMap {
                CVPixelBufferUnlockBaseAddress(confidenceMap, .readOnly)
            }
        }

        guard let depthBase = CVPixelBufferGetBaseAddress(depthMap) else { return }
        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        let rowBytes = CVPixelBufferGetBytesPerRow(depthMap)
        let depths = depthBase.assumingMemoryBound(to: Float32.self)
        let depthRowStride = rowBytes / MemoryLayout<Float32>.size

        let confidences = confidenceMap.flatMap { CVPixelBufferGetBaseAddress($0) }?
            .assumingMemoryBound(to: UInt8.self)
        let confidenceRowStride = confidenceMap.map {
            CVPixelBufferGetBytesPerRow($0) / MemoryLayout<UInt8>.size
        } ?? 0

        // Intrinsics are published for the capture image, which is much
        // larger than the depth map, so they have to be scaled into depth
        // pixels before anything is unprojected.
        let imageResolution = frame.camera.imageResolution
        let scaleX = Float(width) / Float(imageResolution.width)
        let scaleY = Float(height) / Float(imageResolution.height)
        let intrinsics = frame.camera.intrinsics
        let fx = intrinsics[0][0] * scaleX
        let fy = intrinsics[1][1] * scaleY
        let cx = intrinsics[2][0] * scaleX
        let cy = intrinsics[2][1] * scaleY
        guard fx > 0, fy > 0 else { return }

        let cameraTransform = frame.camera.transform

        func depth(_ x: Int, _ y: Int) -> Float {
            depths[y * depthRowStride + x]
        }

        /// Camera-space point for a depth pixel. ARKit's camera looks down
        /// local -Z with +Y up, while image rows run downward, so the Y term
        /// is negated.
        func cameraPoint(_ x: Int, _ y: Int, _ d: Float) -> SIMD3<Float> {
            SIMD3<Float>(
                (Float(x) - cx) * d / fx,
                -(Float(y) - cy) * d / fy,
                -d
            )
        }

        var batch: [Cell: SIMD3<Float>] = [:]
        let stride = Self.pixelStride
        var y = stride
        while y < height - stride {
            var x = stride
            while x < width - stride {
                let d = depth(x, y)
                guard d > 0, d <= Self.maxRangeMeters else {
                    x += stride
                    continue
                }
                if let confidences {
                    let confidence = confidences[y * confidenceRowStride + x]
                    guard confidence == ARConfidenceLevel.high.rawValue else {
                        x += stride
                        continue
                    }
                }

                // Neighbours one step along each axis give two tangents, and
                // their cross product the surface normal. Cheaper and more
                // local than fitting anything.
                let dRight = depth(x + stride, y)
                let dDown = depth(x, y + stride)
                guard dRight > 0, dDown > 0,
                      dRight <= Self.maxRangeMeters, dDown <= Self.maxRangeMeters
                else {
                    x += stride
                    continue
                }

                let p = cameraPoint(x, y, d)
                let right = cameraPoint(x + stride, y, dRight) - p
                let down = cameraPoint(x, y + stride, dDown) - p
                var normal = simd_cross(down, right)
                let length = simd_length(normal)
                guard length > 1e-6 else {
                    x += stride
                    continue
                }
                normal /= length

                let worldPoint = cameraTransform * SIMD4<Float>(p, 1)
                let worldNormal = cameraTransform * SIMD4<Float>(normal, 0)
                guard abs(worldNormal.y) >= Self.minNormalUp else {
                    x += stride
                    continue
                }

                let position = SIMD3<Float>(worldPoint.x, worldPoint.y, worldPoint.z)
                let cell = Cell(
                    x: Int32((position.x / Self.latticeMeters).rounded()),
                    z: Int32((position.z / Self.latticeMeters).rounded())
                )
                // Lowest wins. Vegetation can only ever make a reading read
                // high, never low - the same principle the Dart grid's
                // lowest-band search is built on.
                if let existing = batch[cell], existing.y <= position.y {
                    x += stride
                    continue
                }
                batch[cell] = position
                x += stride
            }
            y += stride
        }

        guard !batch.isEmpty else { return }
        lock.lock()
        for (cell, position) in batch {
            if let existing = pending[cell], existing.y <= position.y { continue }
            pending[cell] = position
        }
        lock.unlock()
    }

    // MARK: - Drain

    /// Everything accumulated since the last drain, as the flat
    /// `[x, y, z, x, y, z, …]` run `MeasureArCodec.decodeGroundSamples`
    /// expects. Destructive: each point is handed over exactly once.
    func drain() -> [Double] {
        lock.lock()
        let snapshot = pending
        pending.removeAll(keepingCapacity: true)
        lock.unlock()

        var flat: [Double] = []
        flat.reserveCapacity(snapshot.count * 3)
        for position in snapshot.values {
            flat.append(Double(position.x))
            flat.append(Double(position.y))
            flat.append(Double(position.z))
        }
        return flat
    }

    func reset() {
        lock.lock()
        pending.removeAll()
        lock.unlock()
    }
}
