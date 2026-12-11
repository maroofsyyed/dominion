import Foundation

/// Sets grouped into one point per training day, for the history screen's charts and table.
public struct SessionPoint: Sendable, Equatable, Identifiable {
    /// Start of the day the session happened.
    public var day: Date
    public var sets: Int
    public var totalReps: Int
    /// Most reps in one set that day.
    public var bestReps: Int
    /// Best range of motion that day (deepest for a squat, furthest for a glute bridge).
    public var bestRange: Double?
    /// Longest hold that day.
    public var bestHold: Double
    /// Clean reps over all reps that day, 0...1; nil with no reps.
    public var cleanRate: Double?
    /// Any set that day answered "Some discomfort" or "Pain".
    public var discomfort: Bool
    /// Longest run of clean reps in one set that day; nil when no set recorded streaks.
    public var bestCleanStreak: Int? = nil
    /// Clean reps past the target, summed over the day.
    public var bonusReps: Int = 0

    public var id: Date { day }
}

public enum SessionHistory {
    /// One point per day, oldest first. `limit` keeps the most recent days.
    public static func sessions(_ records: [SetRecord], exercise: ExerciseSpec, limit: Int = 30,
                                calendar: Calendar = .current) -> [SessionPoint] {
        let byDay = Dictionary(grouping: records.filter { $0.exerciseID == exercise.id }) {
            calendar.startOfDay(for: $0.date)
        }
        let increases = exercise.rangeIncreasesTowardPeak
        let points = byDay.map { day, sets -> SessionPoint in
            let ranges = sets.compactMap(\.bestRange)
            let reps = sets.reduce(0) { $0 + $1.reps }
            let clean = sets.reduce(0) { $0 + $1.cleanReps }
            return SessionPoint(
                day: day, sets: sets.count, totalReps: reps, bestReps: sets.map(\.reps).max() ?? 0,
                bestRange: increases ? ranges.max() : ranges.min(),
                bestHold: sets.map(\.holdSeconds).max() ?? 0,
                cleanRate: reps > 0 ? Double(clean) / Double(reps) : nil,
                discomfort: sets.contains { $0.pain == .discomfort || $0.pain == .pain },
                bestCleanStreak: sets.compactMap(\.bestCleanStreak).max(),
                bonusReps: sets.reduce(0) { $0 + ($1.bonusReps ?? 0) })
        }
        return Array(points.sorted { $0.day < $1.day }.suffix(limit))
    }

    /// The headline for the top of the screen: change in best range (or hold) from the first
    /// shown session to the best of the last one. Nil with fewer than two sessions.
    public static func headline(_ points: [SessionPoint], exercise: ExerciseSpec) -> String? {
        guard points.count >= 2, let first = points.first, let last = points.last else { return nil }
        switch exercise.mode {
        case .hold:
            let change = last.bestHold - first.bestHold
            if change >= 1 { return "\(Int(change.rounded())) s longer hold over \(points.count) sessions" }
            if change > -1 { return "Holding steady over \(points.count) sessions" }
            return "\(points.count) sessions logged"
        case .reps:
            if let a = first.bestRange, let b = last.bestRange,
               let metric = exercise.reps?.metric, exercise.metrics[metric]?.kind == .angle {
                let gained = exercise.rangeIncreasesTowardPeak ? b - a : a - b
                if gained >= SessionProgress.minimumAngleChange {
                    return "\(Int(gained.rounded()))° more range over \(points.count) sessions"
                }
            }
            let change = last.bestReps - first.bestReps
            if change > 0 { return "\(change) more rep\(change == 1 ? "" : "s") per set over \(points.count) sessions" }
            return "\(points.count) sessions logged"
        }
    }
}
