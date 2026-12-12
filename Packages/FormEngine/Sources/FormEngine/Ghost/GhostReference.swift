import Foundation

/// A reference rep for the ghost coach: one clean, full repetition (or a few seconds of a clean hold)
/// as a keypoint trace. The app draws it as a stylised figure; it never judges anything.
///
/// Today's references come from the synthetic generator (`GhostReferenceTests.testRegenerate`). They
/// are replaced by maroof's recorded clean reps: drop a labelled clean `PoseTrace` in
/// `Resources/Ghost/<exercise>.json`. Either way, `GhostReferenceTests` requires every reference to
/// replay through `FormEngine` with zero faults and one full rep, so the coach never demonstrates a fault.
public struct GhostReference: Sendable {
    /// Exercises with a reference rep: the five on the validation path.
    public static let exerciseIDs = ["squat", "push-up", "lunge", "plank", "glute-bridge"]

    public let exerciseID: String
    public let trace: PoseTrace
    /// Frames ready to draw, timestamps from 0.
    public let frames: [PoseFrame]
    /// Seconds in one loop.
    public var duration: Double { frames.last?.timestamp ?? 0 }
    public var aspectRatio: Double { trace.aspectRatio }

    public init(exerciseID: String, trace: PoseTrace) {
        self.exerciseID = exerciseID
        self.trace = trace
        self.frames = trace.poseFrames
    }

    /// The bundled reference for an exercise, or nil when it has none.
    public static func bundled(_ exerciseID: String) -> GhostReference? {
        guard let url = Bundle.module.url(forResource: exerciseID, withExtension: "json", subdirectory: "Ghost"),
              let data = try? Data(contentsOf: url),
              let trace = try? JSONDecoder().decode(PoseTrace.self, from: data) else { return nil }
        return GhostReference(exerciseID: exerciseID, trace: trace)
    }

    /// The frame to draw `t` seconds into the loop (nearest earlier frame; the trace is 30 fps).
    public func frame(at t: Double) -> PoseFrame? {
        guard !frames.isEmpty, duration > 0 else { return frames.first }
        let local = t.truncatingRemainder(dividingBy: duration)
        var lo = 0, hi = frames.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if frames[mid].timestamp <= local { lo = mid } else { hi = mid - 1 }
        }
        return frames[lo]
    }

    /// Stills for Reduce Motion: the start, the bottom (or the middle of a hold), and the return.
    public func keyFrames(spec: ExerciseSpec) -> [PoseFrame] {
        guard let first = frames.first, let last = frames.last else { return [] }
        guard spec.mode == .reps, let metric = spec.reps?.metric, let definition = spec.metrics[metric] else {
            return [frames[frames.count / 2]]
        }
        let evaluator = MetricEvaluator(minConfidence: 0)
        let increases = spec.rangeIncreasesTowardPeak
        // Frames where a joint is missing can't be the bottom: skip them rather than read them as 0.
        let measured = frames.compactMap { f in evaluator.evaluate(definition, in: f).map { (f, $0) } }
        let peak = measured.max { a, b in increases ? a.1 < b.1 : a.1 > b.1 }?.0 ?? frames[frames.count / 2]
        return [first, peak, last]
    }

    /// Joints the ghost highlights: the ones the spec measures (knee, hip, elbow…).
    public static func keyLandmarks(for spec: ExerciseSpec) -> Set<Landmark> {
        var out = Set<Landmark>()
        if let metric = spec.reps?.metric, let m = spec.metrics[metric] { out.formUnion(m.points) }
        for fault in spec.faults { if let m = spec.metrics[fault.metric] { out.formUnion(m.points) } }
        return out
    }
}

/// A hook for real coach video later: an HEVC clip of a coach doing the clean rep. Nothing ships
/// until a clip exists, is ≤ 500 KB, and its pose replays clean through `dominion-eval`.
/// No AI-generated people demonstrate form.
public struct CoachVideoReference: Sendable, Equatable {
    public static let maxBytes = 500_000

    public let exerciseID: String
    public let fileName: String
    public let bytes: Int
    /// Set only after the clip's keypoints passed `dominion-eval` with zero faults and a full rep.
    public let passedEval: Bool

    public init(exerciseID: String, fileName: String, bytes: Int, passedEval: Bool) {
        self.exerciseID = exerciseID
        self.fileName = fileName
        self.bytes = bytes
        self.passedEval = passedEval
    }

    /// Whether the app may show it instead of the drawn ghost.
    public var isUsable: Bool { fileName.hasSuffix(".mov") && bytes <= Self.maxBytes && passedEval }
}
