// Debug only: seeds the app's separate demo history store. Never in a Release build.
#if DEBUG
import Foundation

/// Plausible history for screenshots and UI tests: a session most days, three sets each, slowly
/// getting better, with one uncomfortable session so the "back off" path shows up in the data too.
public enum DemoHistory {
    /// The exercises that get history: the five on the validation path.
    public static let exerciseIDs = DemoMotion.exercisesWithGeometry

    /// `days` days of sessions ending yesterday (today is left empty so today's plan is computed from
    /// the last session, as it would be for a real person). Every third day is a rest day.
    /// `trainedToday` also adds today's sets for every exercise (the "Done for today" state).
    public static func records(days: Int, library: ExerciseLibrary, trainedToday: Bool = false, now: Date = Date(),
                               calendar: Calendar = .current) -> [SetRecord] {
        guard days > 0 else { return [] }
        var out: [SetRecord] = []
        let start = calendar.startOfDay(for: now)
        for id in exerciseIDs {
            guard let spec = library[id] else { continue }
            var session = 0
            for dayIndex in stride(from: days, through: trainedToday ? 0 : 1, by: -1) where dayIndex % 3 != 0 || dayIndex == 0 {
                guard let day = calendar.date(byAdding: .day, value: -dayIndex, to: start),
                      let date = calendar.date(byAdding: .hour, value: 18, to: day) else { continue }
                for set in 1...Progression.sets {
                    let when = date.addingTimeInterval(Double(set - 1) * 150)
                    out.append(record(spec, session: session, set: set, date: when))
                }
                session += 1
            }
        }
        return out.sorted { $0.date < $1.date }
    }

    static func record(_ spec: ExerciseSpec, session: Int, set: Int, date: Date) -> SetRecord {
        var r = SetRecord(summary: SetSummary(exercise: spec), exercise: spec, setNumber: set, date: date)
        let progress = Double(session)
        switch spec.mode {
        case .reps:
            // Starts at 8, adds about a rep every two sessions, a rep fewer on the last set.
            let reps = 8 + session / 2 - (set == Progression.sets ? 1 : 0)
            r.reps = reps
            let faulty = session < 3 ? 2 : (set == Progression.sets ? 1 : 0)
            r.cleanReps = reps - faulty
            r.bestCleanStreak = reps - faulty   // the faulty reps come first, as form settles in
            r.targetReps = reps
            r.bonusReps = 0
            r.partialReps = session < 2 ? 1 : 0
            r.averageRepDuration = 2.4 - min(0.6, progress * 0.04)
            if let reps = spec.reps {
                // Range improves towards the peak: deeper squat, lower push-up, higher bridge.
                let improvement = min(1, progress / 8)
                let span = reps.peak - reps.start
                r.bestRange = reps.peak - span * 0.15 * (1 - improvement)
                r.rangeMetric = reps.metric
            }
            if faulty > 0, let fault = spec.faults.first { r.faults = [fault.id: faulty] }
        case .hold:
            r.holdSeconds = Double(20 + session * 3 - (set == Progression.sets ? 4 : 0))
            if session < 3, let fault = spec.faults.first { r.faults = [fault.id: 1] }
        }
        if session == 2, set == Progression.sets { r.pain = .discomfort }
        else { r.pain = .fine }
        return r
    }
}
#endif
