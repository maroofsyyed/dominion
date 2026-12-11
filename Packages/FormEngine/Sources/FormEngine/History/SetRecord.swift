import Foundation

/// One finished set, as stored in history. Numbers only: no keypoints, no video.
public struct SetRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var date: Date
    public var exerciseID: String
    public var setNumber: Int
    public var reps: Int
    public var cleanReps: Int
    public var partialReps: Int
    public var holdSeconds: Double
    /// Furthest point of the rep metric reached in the set (deepest knee angle in a squat):
    /// the range-of-motion number tracked across sessions.
    public var bestRange: Double?
    /// The metric `bestRange` measures, from the spec (for example "knee").
    public var rangeMetric: String?
    public var averageRepDuration: Double?
    /// Fault id to number of times it fired.
    public var faults: [String: Int]
    /// The answer to "How did that feel?", if given.
    public var pain: SafetyGuard.PainResponse?
    /// Longest run of consecutive clean reps. Nil in records saved before streaks existed.
    public var bestCleanStreak: Int?
    /// Clean reps past the set's target. Nil when the set had no target.
    public var bonusReps: Int?
    /// The rep target the set was done against.
    public var targetReps: Int?

    public init(summary: SetSummary, exercise: ExerciseSpec, setNumber: Int, date: Date = Date(),
                pain: SafetyGuard.PainResponse? = nil, id: UUID = UUID()) {
        self.id = id
        self.date = date
        self.exerciseID = exercise.id
        self.setNumber = setNumber
        self.reps = summary.reps.count
        self.cleanReps = summary.cleanReps
        self.partialReps = summary.partialReps
        self.holdSeconds = summary.holdSeconds
        self.averageRepDuration = summary.averageRepDuration
        self.faults = Dictionary(summary.faultCounts.map { ($0.id, $0.count) }, uniquingKeysWith: +)
        self.pain = pain
        if summary.mode == .reps {
            self.bestCleanStreak = summary.bestCleanStreak
            self.targetReps = summary.target
            self.bonusReps = summary.target == nil ? nil : summary.bonusReps
        }
        if let reps = exercise.reps, !summary.reps.isEmpty {
            let extremes = summary.reps.map(\.extremeValue)
            self.bestRange = exercise.rangeIncreasesTowardPeak ? extremes.max() : extremes.min()
            self.rangeMetric = reps.metric
        } else {
            self.bestRange = nil
            self.rangeMetric = nil
        }
    }
}

extension ExerciseSpec {
    /// True when the rep metric grows on the way to the peak (for example a hip angle opening in a
    /// glute bridge); false when it shrinks (a knee angle closing in a squat).
    public var rangeIncreasesTowardPeak: Bool {
        guard let reps else { return true }
        return reps.peak > reps.start
    }
}

extension SafetyGuard.PainResponse: Codable {}
