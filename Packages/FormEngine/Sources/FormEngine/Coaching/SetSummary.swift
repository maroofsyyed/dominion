import Foundation

/// Everything measured in one set. This is what the coach model sees, so it holds facts only.
public struct SetSummary: Sendable, Equatable {
    public struct FaultCount: Sendable, Equatable {
        public var id: String
        public var title: String
        public var cue: String
        public var severity: Severity
        public var count: Int
        /// Worst measured value of the fault's metric.
        public var worstValue: Double
        public var metric: String
        public var threshold: Double
    }

    public let exerciseID: String
    public let exerciseName: String
    public let mode: ExerciseMode
    public private(set) var reps: [RepSummary] = []
    public private(set) var partialReps = 0
    public private(set) var holdSeconds = 0.0
    public private(set) var trackingLosses = 0
    public private(set) var faultCounts: [FaultCount] = []

    public init(exercise: ExerciseSpec) {
        exerciseID = exercise.id
        exerciseName = exercise.name
        mode = exercise.mode
    }

    public var cleanReps: Int { reps.filter(\.isClean).count }

    public var averageRepDuration: Double? {
        guard !reps.isEmpty else { return nil }
        return reps.map(\.duration).reduce(0, +) / Double(reps.count)
    }

    /// Faults sorted by severity, then frequency.
    public var topFaults: [FaultCount] {
        faultCounts.sorted { a, b in
            if a.severity != b.severity { return a.severity > b.severity }
            return a.count > b.count
        }
    }

    public mutating func record(_ events: [FormEvent]) {
        for event in events { record(event) }
    }

    public mutating func record(_ event: FormEvent) {
        switch event {
        case let .repCompleted(rep):
            reps.append(rep)
        case .partialRep:
            partialReps += 1
        case let .holdEnded(seconds):
            holdSeconds = max(holdSeconds, seconds)
        case .trackingLost:
            trackingLosses += 1
        case let .fault(f):
            if let i = faultCounts.firstIndex(where: { $0.id == f.faultID }) {
                faultCounts[i].count += 1
                let worse = f.value > f.threshold ? max(faultCounts[i].worstValue, f.value)
                                                  : min(faultCounts[i].worstValue, f.value)
                faultCounts[i].worstValue = worse
            } else {
                faultCounts.append(FaultCount(id: f.faultID, title: f.title, cue: f.cue, severity: f.severity,
                                              count: 1, worstValue: f.value, metric: f.metric, threshold: f.threshold))
            }
        case .holdStarted, .holdTargetReached, .trackingRecovered:
            break
        }
    }

    /// Call when the set ends during a hold, so an unfinished hold still counts.
    public mutating func recordHoldInProgress(seconds: Double) {
        holdSeconds = max(holdSeconds, seconds)
    }

    /// A deterministic end-of-set summary, used when no on-device language model is available
    /// and as the fallback when the model is slow.
    public func templateFeedback() -> String {
        var parts: [String] = []
        switch mode {
        case .reps:
            if reps.isEmpty && partialReps == 0 { return "No reps detected. Check the camera setup and try again." }
            parts.append("\(reps.count) reps, \(cleanReps) clean.")
            if partialReps > 0 { parts.append("\(partialReps) didn't reach full range.") }
        case .hold:
            parts.append("Held for \(Int(holdSeconds.rounded())) seconds.")
        }
        if let top = topFaults.first {
            let times = top.count == 1 ? "once" : "\(top.count) times"
            parts.append("Main thing to fix: \(top.title.lowercased()) (\(times)). \(top.cue)")
        } else if mode == .reps ? !reps.isEmpty : holdSeconds > 0 {
            parts.append("Form looked solid. Keep it up.")
        }
        return parts.joined(separator: " ")
    }
}
