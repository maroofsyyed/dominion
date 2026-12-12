import Foundation

public enum ExerciseCategory: String, Codable, Sendable, CaseIterable {
    case calisthenics, yoga
}

public enum ExerciseMode: String, Codable, Sendable {
    /// Counted repetitions (squat, push-up).
    case reps
    /// Timed static hold (plank, warrior II).
    case hold
}

/// Where the camera should be relative to the person.
public enum CameraView: String, Codable, Sendable {
    case side, front, any
}

public enum Severity: String, Codable, Sendable, Comparable, CaseIterable {
    /// Technique refinement.
    case info
    /// Form breakdown worth correcting now.
    case warning
    /// Safety: always spoken, using the pre-written line, with no model in the loop.
    case critical

    var rank: Int {
        switch self {
        case .info: return 0
        case .warning: return 1
        case .critical: return 2
        }
    }

    public static func < (lhs: Severity, rhs: Severity) -> Bool { lhs.rank < rhs.rank }
}

/// How a metric picks between the left and right side of the body.
public enum SideMode: String, Codable, Sendable {
    case left, right
    /// The side the pose model is most confident about (the side facing the camera).
    case visible
    /// Mean, min or max over whichever sides are visible.
    case mean, min, max
    /// Midpoints of left and right landmarks (both sides needed).
    case mid
}

public enum MetricKind: String, Codable, Sendable {
    /// Interior angle at the middle point of three landmarks, 0...180 degrees.
    case angle
    /// Angle of a two-landmark segment from vertical (0...180) or horizontal (0...90).
    case inclination
    /// Signed distance of the middle landmark from the line through the outer two,
    /// relative to the line length. Positive = below the line.
    case lineDeviation
    /// Width between left and right of the first landmark divided by the width of the second.
    case widthRatio
    /// Height of the first landmark above the second, divided by a reference length.
    case verticalOffset
    /// Angle from horizontal of the line joining the left and right landmark, 0...90.
    case tilt
    /// Height gap between the first landmark on the lifted side (the side where it's higher) and the
    /// second landmark on the other side, divided by torso length (mid-shoulder to mid-hip). Tree pose:
    /// the lifted foot against the standing knee; near 0 means the foot rests on the knee.
    case crossVerticalGap
}

public enum InclinationReference: String, Codable, Sendable {
    case vertical, horizontal
}

/// A named measurement computed from keypoints every frame.
public struct MetricSpec: Codable, Sendable, Equatable {
    public var kind: MetricKind
    public var points: [Landmark]
    public var side: SideMode
    /// For `inclination`.
    public var reference: InclinationReference?
    /// For `verticalOffset`: one landmark means its left-right width; two mean the
    /// segment between them. Defaults to the torso (shoulder to hip).
    public var normalizeBy: [Landmark]?

    public init(kind: MetricKind, points: [Landmark], side: SideMode = .visible,
                reference: InclinationReference? = nil, normalizeBy: [Landmark]? = nil) {
        self.kind = kind
        self.points = points
        self.side = side
        self.reference = reference
        self.normalizeBy = normalizeBy
    }

    enum CodingKeys: String, CodingKey {
        case kind = "type", points, side, reference, normalizeBy
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(MetricKind.self, forKey: .kind)
        points = try c.decode([Landmark].self, forKey: .points)
        side = try c.decodeIfPresent(SideMode.self, forKey: .side) ?? .visible
        reference = try c.decodeIfPresent(InclinationReference.self, forKey: .reference)
        normalizeBy = try c.decodeIfPresent([Landmark].self, forKey: .normalizeBy)
    }
}

/// A metric must lie inside `[min, max]` (either bound optional).
public struct Condition: Codable, Sendable, Equatable {
    public var metric: String
    public var min: Double?
    public var max: Double?

    public init(metric: String, min: Double? = nil, max: Double? = nil) {
        self.metric = metric
        self.min = min
        self.max = max
    }

    public func isSatisfied(by value: Double) -> Bool {
        if let lo = min, value < lo { return false }
        if let hi = max, value > hi { return false }
        return true
    }
}

/// Phase of a repetition.
public enum RepPhase: String, Codable, Sendable, CaseIterable {
    /// Not yet seen in the start position.
    case setup
    /// In the start position, between reps.
    case start
    /// Moving from start toward the peak.
    case moving
    /// At the peak of the rep (bottom of a squat, top of a bridge).
    case peak
    /// Moving from the peak back to start.
    case returning
}

/// How reps are counted: the metric travels from `start` to `peak` and back.
/// `start > peak` (a squat's knee angle) and `start < peak` (a bridge's hip angle) both work.
public struct RepSpec: Codable, Sendable, Equatable {
    public var metric: String
    public var start: Double
    public var peak: Double
    /// Reps faster than this are ignored as noise. Seconds.
    public var minDuration: Double?
    /// Spoken when a rep turns back before reaching the peak.
    public var partialCue: String?
    /// Body position required for counting (for example "body roughly horizontal" for a
    /// push-up). While any condition fails, reps and faults are paused.
    public var gate: [Condition]?

    public init(metric: String, start: Double, peak: Double, minDuration: Double? = nil,
                partialCue: String? = nil, gate: [Condition]? = nil) {
        self.metric = metric
        self.start = start
        self.peak = peak
        self.minDuration = minDuration
        self.partialCue = partialCue
        self.gate = gate
    }
}

/// A timed hold: the person is "in pose" while all conditions hold.
public struct HoldSpec: Codable, Sendable, Equatable {
    public var conditions: [Condition]
    public var targetSeconds: Double?

    public init(conditions: [Condition], targetSeconds: Double? = nil) {
        self.conditions = conditions
        self.targetSeconds = targetSeconds
    }
}

/// A named form fault, triggered when a metric goes above or below a threshold for long enough.
public struct FaultSpec: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    /// The pre-written spoken cue. Always safe to play without a language model.
    public var cue: String
    public var severity: Severity
    public var metric: String
    public var above: Double?
    public var below: Double?
    /// Rep phases in which the fault is checked. Defaults to every active phase.
    public var phases: [RepPhase]?
    /// Seconds the violation must last before it counts. Defaults to 0.2.
    public var minDuration: Double?

    public init(id: String, title: String, cue: String, severity: Severity, metric: String,
                above: Double? = nil, below: Double? = nil, phases: [RepPhase]? = nil, minDuration: Double? = nil) {
        self.id = id
        self.title = title
        self.cue = cue
        self.severity = severity
        self.metric = metric
        self.above = above
        self.below = below
        self.phases = phases
        self.minDuration = minDuration
    }

    public func isViolated(by value: Double) -> Bool {
        if let a = above, value > a { return true }
        if let b = below, value < b { return true }
        return false
    }

    /// The threshold that the value crossed.
    func threshold(for value: Double) -> Double? {
        if let a = above, value > a { return a }
        if let b = below, value < b { return b }
        return above ?? below
    }
}

public enum SpecStatus: String, Codable, Sendable {
    /// Thresholds are first guesses and have not been checked against labelled reps.
    case draft
    /// Thresholds were tuned against labelled recordings.
    case validated
}

/// Everything the engine needs to coach one exercise. Stored as JSON, one file per exercise.
public struct ExerciseSpec: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var category: ExerciseCategory
    public var mode: ExerciseMode
    public var cameraView: CameraView
    /// Shown and spoken before the set: where to put the phone and how to start.
    public var setup: String
    public var status: SpecStatus
    /// Keypoints below this confidence are treated as missing. Defaults to 0.3.
    public var minConfidence: Double?
    public var metrics: [String: MetricSpec]
    public var reps: RepSpec?
    public var hold: HoldSpec?
    public var faults: [FaultSpec]
    /// The next variation up the ladder (knee push-up → push-up), suggested once this one is easy.
    public var harder: String?
    /// The two watch points from docs/FORM_REFERENCE.md, shown and spoken in the form preview ("Chest up").
    public var watchPoints: [String]?
    /// Equipment the exercise can't be done without. Nil: bodyweight only.
    public var requires: [Equipment]?

    public init(id: String, name: String, category: ExerciseCategory, mode: ExerciseMode,
                cameraView: CameraView, setup: String, status: SpecStatus = .draft,
                minConfidence: Double? = nil, metrics: [String: MetricSpec],
                reps: RepSpec? = nil, hold: HoldSpec? = nil, faults: [FaultSpec] = [], harder: String? = nil,
                watchPoints: [String]? = nil, requires: [Equipment]? = nil) {
        self.id = id
        self.name = name
        self.category = category
        self.mode = mode
        self.cameraView = cameraView
        self.setup = setup
        self.status = status
        self.minConfidence = minConfidence
        self.metrics = metrics
        self.reps = reps
        self.hold = hold
        self.faults = faults
        self.harder = harder
        self.watchPoints = watchPoints
        self.requires = requires
    }

    /// Metrics that must be measurable for the engine to judge anything.
    public var requiredMetrics: [String] {
        var names: [String] = []
        if let reps { names.append(reps.metric); names += (reps.gate ?? []).map(\.metric) }
        if let hold { names += hold.conditions.map(\.metric) }
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
}
