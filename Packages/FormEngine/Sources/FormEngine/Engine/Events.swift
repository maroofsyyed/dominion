import Foundation

/// A fault that happened during a rep or hold.
public struct FaultOccurrence: Sendable, Equatable, Codable {
    public var id: String
    public var title: String
    public var severity: Severity
    /// Worst value of the metric while the fault was active.
    public var worstValue: Double
}

/// Emitted the moment a fault becomes active.
public struct FaultEvent: Sendable, Equatable, Codable {
    public var faultID: String
    public var title: String
    public var cue: String
    public var severity: Severity
    public var metric: String
    public var value: Double
    public var threshold: Double
    /// 1-based rep the fault belongs to, for rep exercises.
    public var repIndex: Int?
    public var timestamp: TimeInterval
}

public struct RepSummary: Sendable, Equatable, Codable {
    /// 1-based.
    public var index: Int
    /// Seconds from leaving the start position to returning to it.
    public var duration: Double
    /// Seconds spent getting to the peak (the lowering phase of a squat).
    public var timeToPeak: Double
    /// The furthest value of the rep metric reached (deepest knee angle, for example).
    public var extremeValue: Double
    public var faults: [FaultOccurrence]
    public var timestamp: TimeInterval

    public var isClean: Bool { faults.isEmpty }
}

/// A rep that turned back before reaching the peak.
public struct PartialRep: Sendable, Equatable, Codable {
    /// How far toward the peak it got, 0...1.
    public var progress: Double
    public var extremeValue: Double
    public var cue: String?
    public var timestamp: TimeInterval
}

public enum FormEvent: Sendable, Equatable {
    case repCompleted(RepSummary)
    case partialRep(PartialRep)
    case fault(FaultEvent)
    case holdStarted(TimeInterval)
    case holdEnded(seconds: Double)
    case holdTargetReached(seconds: Double)
    /// Required body points are not visible. Feedback stops until they return.
    case trackingLost(missingMetrics: [String])
    case trackingRecovered
}

public enum TrackingState: Sendable, Equatable {
    /// Every required metric is measurable.
    case tracking
    /// Briefly missing; the engine holds its state and waits.
    case uncertain
    /// Missing for long enough that the person should be told.
    case lost(missingMetrics: [String])
}

/// The engine's output for one frame.
public struct FrameResult: Sendable, Equatable {
    public var timestamp: TimeInterval
    public var tracking: TrackingState
    public var metrics: [String: Double]
    /// Whether the body is in the position the exercise needs (rep gate or hold conditions).
    public var inPosition: Bool
    public var phase: RepPhase?
    public var repCount: Int
    /// Seconds in the current hold, for hold exercises.
    public var holdSeconds: Double
    public var activeFaults: [String]
    public var events: [FormEvent]
}
