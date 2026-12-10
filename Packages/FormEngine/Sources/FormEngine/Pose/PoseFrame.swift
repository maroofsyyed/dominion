import Foundation

/// A 2D vector in pose space.
public struct Vec2: Equatable, Sendable, Codable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    public static func * (a: Vec2, s: Double) -> Vec2 { Vec2(a.x * s, a.y * s) }

    public var length: Double { (x * x + y * y).squareRoot() }
    public func dot(_ o: Vec2) -> Double { x * o.x + y * o.y }
    /// z component of the 3D cross product.
    public func cross(_ o: Vec2) -> Double { x * o.y - y * o.x }
    public static func midpoint(_ a: Vec2, _ b: Vec2) -> Vec2 { Vec2((a.x + b.x) / 2, (a.y + b.y) / 2) }
}

/// One detected keypoint.
///
/// Coordinates are normalized image coordinates with the origin at the top left and
/// **y pointing down** (MediaPipe's convention). Adapters for Apple Vision, whose origin
/// is bottom left, must flip y.
public struct Keypoint: Equatable, Sendable, Codable {
    public var position: Vec2
    /// 0...1, as reported by the pose model.
    public var confidence: Double

    public init(x: Double, y: Double, confidence: Double) {
        self.position = Vec2(x, y)
        self.confidence = confidence
    }

    public init(position: Vec2, confidence: Double) {
        self.position = position
        self.confidence = confidence
    }
}

/// All keypoints detected in one camera frame.
public struct PoseFrame: Sendable, Equatable {
    /// Seconds, monotonic (for example the capture presentation timestamp).
    public var timestamp: TimeInterval
    public var keypoints: [Joint: Keypoint]
    /// Width divided by height of the source image, in the orientation the keypoints use.
    /// Needed because normalized x and y have different scales on non-square images;
    /// angles are wrong without it.
    public var aspectRatio: Double

    public init(timestamp: TimeInterval, keypoints: [Joint: Keypoint], aspectRatio: Double = 1) {
        self.timestamp = timestamp
        self.keypoints = keypoints
        self.aspectRatio = aspectRatio
    }

    /// The keypoint in aspect-corrected space (x scaled by the aspect ratio), so that
    /// one unit is the same physical length on both axes. Neck and root fall back to
    /// shoulder and hip midpoints when the model does not report them.
    public func point(_ joint: Joint) -> Keypoint? {
        if let k = keypoints[joint] {
            return Keypoint(position: Vec2(k.position.x * aspectRatio, k.position.y), confidence: k.confidence)
        }
        switch joint {
        case .neck: return midpoint(.leftShoulder, .rightShoulder)
        case .root: return midpoint(.leftHip, .rightHip)
        default: return nil
        }
    }

    private func midpoint(_ a: Joint, _ b: Joint) -> Keypoint? {
        guard let ka = point(a), let kb = point(b) else { return nil }
        return Keypoint(position: .midpoint(ka.position, kb.position), confidence: min(ka.confidence, kb.confidence))
    }
}
