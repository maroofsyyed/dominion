import Foundation

/// The end-of-session moment ("Your baseline is set."): measured facts only, from the day's sets.
public struct SessionReveal: Sendable, Equatable {
    public struct Baseline: Sendable, Equatable {
        public var exerciseName: String
        /// "8 reps", "30 s hold", "92° knee".
        public var value: String
    }

    public var totalReps: Int
    public var cleanReps: Int
    public var bestCleanStreak: Int
    /// The fault that fired most today, by title: what we'll work on next.
    public var focusFault: String?
    public var baselines: [Baseline]

    /// Builds the reveal from one day's records. Empty when there were no sets.
    public static func make(from records: [SetRecord], library: ExerciseLibrary) -> SessionReveal? {
        guard !records.isEmpty else { return nil }
        var faults: [String: Int] = [:]
        for r in records { for (id, n) in r.faults { faults[id, default: 0] += n } }
        let byExercise = Dictionary(grouping: records, by: \.exerciseID)
        let focus = faults.max { a, b in a.value < b.value || (a.value == b.value && a.key > b.key) }.flatMap { top in
            byExercise.keys.lazy.compactMap { library[$0]?.faults.first { $0.id == top.key }?.title }.first
        }
        let order = records.map(\.exerciseID).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let baselines: [Baseline] = order.compactMap { id in
            guard let spec = library[id], let sets = byExercise[id] else { return nil }
            switch spec.mode {
            case .hold:
                let best = Int((sets.map(\.holdSeconds).max() ?? 0).rounded())
                return Baseline(exerciseName: spec.name, value: "\(best) s hold")
            case .reps:
                let reps = sets.map(\.reps).max() ?? 0
                let ranges = sets.compactMap(\.bestRange)
                let metric = spec.reps?.metric
                if let metric, spec.metrics[metric]?.kind == .angle, !ranges.isEmpty {
                    let best = spec.rangeIncreasesTowardPeak ? ranges.max()! : ranges.min()!
                    return Baseline(exerciseName: spec.name, value: "\(reps) reps · \(Int(best.rounded()))° \(metric)")
                }
                return Baseline(exerciseName: spec.name, value: "\(reps) reps")
            }
        }
        return SessionReveal(totalReps: records.reduce(0) { $0 + $1.reps },
                             cleanReps: records.reduce(0) { $0 + $1.cleanReps },
                             bestCleanStreak: records.compactMap(\.bestCleanStreak).max() ?? 0,
                             focusFault: focus, baselines: baselines)
    }
}
