import Foundation

/// Compares a set with the best set of the last session on an earlier day: the cross-session
/// progress Hinge's TrueMotion and Tempo show, from measured numbers only.
public struct SessionProgress: Sendable, Equatable {
    /// Facts for the coach prompt, one per line.
    public var facts: [String]
    /// One short line for the review screen, or nil when nothing changed enough to mention.
    public var headline: String?

    public static let empty = SessionProgress(facts: [], headline: nil)

    /// Range changes smaller than this (degrees, or 5 % for unitless metrics) are noise.
    public static let minimumAngleChange = 3.0

    public static func compare(_ current: SetRecord, history: [SetRecord], exercise: ExerciseSpec,
                               calendar: Calendar = .current) -> SessionProgress {
        let earlier = history.filter {
            $0.exerciseID == current.exerciseID && $0.id != current.id && $0.date < current.date
                && !calendar.isDate($0.date, inSameDayAs: current.date)
        }
        guard let lastDay = earlier.map(\.date).max() else { return .empty }
        let lastSession = earlier.filter { calendar.isDate($0.date, inSameDayAs: lastDay) }

        var facts: [String] = []
        var headlines: [String] = []

        switch exercise.mode {
        case .reps:
            let bestReps = lastSession.map(\.reps).max() ?? 0
            facts.append("REPS: \(current.reps) this set; best set last session \(bestReps)")
            if let now = current.bestRange, let metric = current.rangeMetric {
                let ranges = lastSession.compactMap(\.bestRange)
                let increases = exercise.rangeIncreasesTowardPeak
                if let before = increases ? ranges.max() : ranges.min() {
                    let gained = increases ? now - before : before - now
                    let isAngle = exercise.metrics[metric]?.kind == .angle
                    let threshold = isAngle ? minimumAngleChange : abs(before) * 0.05
                    let word = increases ? "furthest" : "deepest"
                    let verdict = gained >= threshold ? "more range" : gained <= -threshold ? "less range" : "about the same"
                    facts.append("RANGE: \(word) \(metric) " + String(format: "%.0f this set vs %.0f last session", now, before)
                                 + " (\(verdict))")
                    if gained >= threshold {
                        headlines.append(isAngle
                            ? String(format: "More range than last time: %.0f° vs %.0f°", now, before)
                            : "More range than last time")
                    }
                }
            }
            if current.reps > bestReps, bestReps > 0 {
                headlines.append("\(current.reps - bestReps) more rep\(current.reps - bestReps == 1 ? "" : "s") than your best set last time")
            }
            let lastClean = lastSession.max { $0.reps < $1.reps }
            if let lastClean, lastClean.reps > 0, current.reps > 0 {
                let before = Double(lastClean.cleanReps) / Double(lastClean.reps)
                let now = Double(current.cleanReps) / Double(current.reps)
                facts.append(String(format: "CLEAN REPS: %.0f%% this set vs %.0f%% last session", now * 100, before * 100))
                if now - before >= 0.2 { headlines.append("Cleaner form than last time") }
            }
        case .hold:
            let best = lastSession.map(\.holdSeconds).max() ?? 0
            facts.append(String(format: "HOLD: %.0f s this set vs best %.0f s last session", current.holdSeconds, best))
            if current.holdSeconds - best >= 3, best > 0 {
                headlines.append(String(format: "%.0f s longer than last time", current.holdSeconds - best))
            }
        }
        return SessionProgress(facts: facts, headline: headlines.first)
    }
}
