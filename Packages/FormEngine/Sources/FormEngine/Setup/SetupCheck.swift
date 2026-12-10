import Foundation

/// Checks the camera setup before a set: can we see every body part the exercise needs, is the
/// whole body in frame, and is the camera at the angle the exercise prescribes. Bad framing is the
/// top cause of wrong feedback, so the app runs this before every set and keeps quiet until it passes.
public enum SetupCheck {
    public enum Issue: Sendable, Equatable {
        case noPerson
        case bodyPartsHidden([Landmark])
        /// Part of the body is cut off at the edge of the frame.
        case cutOff
        case tooFar
        case wrongView(expected: CameraView)

        /// What to say to fix it.
        public var instruction: String {
            switch self {
            case .noPerson:
                return "Step into the frame so I can see you."
            case let .bodyPartsHidden(parts):
                var names: [String] = []
                for part in parts where !names.contains(part.spokenName) { names.append(part.spokenName) }
                return "I can't see your \(names.prefix(2).joined(separator: " and ")). Step back or move the phone."
            case .cutOff:
                return "Step back a little. Part of you is out of frame."
            case .tooFar:
                return "Come a little closer to the phone."
            case let .wrongView(expected):
                return expected == .side ? "Turn side-on to the camera." : "Face the camera."
            }
        }
    }

    public struct Result: Sendable, Equatable {
        public var issues: [Issue]
        /// Front or side, as estimated from shoulder width against torso length; nil if unclear.
        public var detectedView: CameraView?
        public var isReady: Bool { issues.isEmpty }
        /// The single most important fix.
        public var instruction: String? { issues.first?.instruction }
    }

    /// Thresholds, exposed for tuning.
    public static let edgeMargin = 0.02
    public static let minBodyExtent = 0.3
    public static let frontRatio = 0.55
    public static let sideRatio = 0.35

    public static func evaluate(_ frame: PoseFrame?, spec: ExerciseSpec) -> Result {
        let minConfidence = spec.minConfidence ?? 0.3
        guard let frame else { return Result(issues: [.noPerson], detectedView: nil) }
        let visible = frame.keypoints.filter { $0.value.confidence >= minConfidence }
        guard visible.count >= 4 else { return Result(issues: [.noPerson], detectedView: nil) }

        var issues: [Issue] = []

        // 1. Every landmark the spec measures must be visible on at least one side.
        let needed = Set(spec.metrics.values.flatMap { $0.points + ($0.normalizeBy ?? []) })
        let hidden = Landmark.allCases.filter { needed.contains($0) }.filter { landmark in
            let sides: [Side] = landmark.isPaired ? [.left, .right] : [.left]
            return !sides.contains { side in
                (frame.point(Joint.resolve(landmark, side))?.confidence ?? 0) >= minConfidence
            }
        }
        if !hidden.isEmpty { issues.append(.bodyPartsHidden(hidden)) }

        // 2. Framing: nothing at the edge, body big enough to measure.
        let xs = visible.values.map(\.position.x), ys = visible.values.map(\.position.y)
        if let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() {
            if minX < edgeMargin || maxX > 1 - edgeMargin || minY < edgeMargin || maxY > 1 - edgeMargin {
                issues.append(.cutOff)
            } else if max(maxX - minX, maxY - minY) < minBodyExtent {
                issues.append(.tooFar)
            }
        }

        // 3. Camera angle.
        let view = detectView(frame, minConfidence: minConfidence)
        if let view, spec.cameraView != .any, view != spec.cameraView {
            issues.append(.wrongView(expected: spec.cameraView))
        }
        return Result(issues: issues, detectedView: view)
    }

    /// Side-on, the shoulders overlap and look narrow next to the torso; facing the camera they're wide.
    static func detectView(_ frame: PoseFrame, minConfidence: Double) -> CameraView? {
        func p(_ j: Joint) -> Vec2? {
            guard let k = frame.point(j), k.confidence >= minConfidence else { return nil }
            return k.position
        }
        guard let ls = p(.leftShoulder), let rs = p(.rightShoulder),
              let lh = p(.leftHip), let rh = p(.rightHip) else { return nil }
        let torso = Geometry.distance(.midpoint(ls, rs), .midpoint(lh, rh))
        guard torso > Geometry.epsilon else { return nil }
        let ratio = Geometry.distance(ls, rs) / torso
        if ratio >= frontRatio { return .front }
        if ratio <= sideRatio { return .side }
        return nil
    }
}

/// Requires the setup to pass continuously for a moment before declaring it ready, so a lucky frame
/// doesn't start the set.
public struct SetupMonitor: Sendable {
    public let spec: ExerciseSpec
    public var holdFor: TimeInterval = 1.0
    private var readySince: TimeInterval?

    public init(spec: ExerciseSpec) {
        self.spec = spec
    }

    /// Returns the latest check and whether it has passed for `holdFor` seconds.
    public mutating func update(_ frame: PoseFrame?, at time: TimeInterval) -> (result: SetupCheck.Result, isStable: Bool) {
        let result = SetupCheck.evaluate(frame, spec: spec)
        if result.isReady {
            let since = readySince ?? time
            readySince = since
            return (result, time - since >= holdFor)
        }
        readySince = nil
        return (result, false)
    }
}

extension Landmark {
    public var spokenName: String {
        switch self {
        case .nose, .eye, .ear: return "head"
        case .neck: return "neck"
        case .shoulder: return "shoulders"
        case .elbow: return "elbows"
        case .wrist: return "hands"
        case .root, .hip: return "hips"
        case .knee: return "knees"
        case .ankle: return "feet"
        }
    }
}
