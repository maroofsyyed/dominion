import Foundation

/// Today's target for one exercise, from the person's own history: the progression Tempo builds
/// programs on, as plain rules a coach would use ("double progression"): add a rep when every set
/// was clean, hold when form slipped or something felt off, back off after pain, and move to the
/// harder variation once the reps are easy.
public struct SessionPlan: Sendable, Equatable {
    public var exerciseID: String
    public var sets: Int
    /// Reps per set, for rep exercises.
    public var targetReps: Int?
    /// Seconds per hold, for holds.
    public var targetSeconds: Int?
    /// One short sentence: why this target.
    public var reason: String
    /// A harder variation to try instead, when this one has become easy.
    public var tryHarder: String?

    /// "3 × 10" or "3 × 30 s".
    public var label: String {
        if let r = targetReps { return "\(sets) × \(r)" }
        return "\(sets) × \(targetSeconds ?? 0) s"
    }
}

public enum Progression {
    public static let sets = 3
    public static let startReps = 8
    /// Past this many clean reps, the harder variation is the better challenge.
    public static let graduateReps = 15
    public static let holdStep = 5
    public static let maxHold = 120

    /// Plans today's sets from history. Sets from today are ignored, so coming back later the same
    /// day doesn't move the target.
    /// `profile` (the day-one answers) shapes the first target when there's no history yet.
    public static func plan(for exercise: ExerciseSpec, history: [SetRecord], library: ExerciseLibrary? = nil,
                            profile: TrainingProfile? = nil,
                            now: Date = Date(), calendar: Calendar = .current) -> SessionPlan {
        let earlier = history.filter {
            $0.exerciseID == exercise.id && !calendar.isDate($0.date, inSameDayAs: now) && $0.date < now
        }
        guard let lastDay = earlier.map(\.date).max() else { return firstPlan(for: exercise, profile: profile) }
        let last = earlier.filter { calendar.isDate($0.date, inSameDayAs: lastDay) }

        let pain = last.contains { $0.pain == .pain }
        let discomfort = last.contains { $0.pain == .discomfort }

        // Pain comes first, even after a set with no reps or no hold: never hand back a full first target.
        if pain, last.allSatisfy({ $0.reps == 0 && $0.holdSeconds < 1 }) {
            let first = firstPlan(for: exercise, profile: profile, sets: 2)
            return SessionPlan(exerciseID: exercise.id, sets: 2,
                               targetReps: first.targetReps.map { max(3, $0 - 2) },
                               targetSeconds: first.targetSeconds.map { max(10, $0 / 2) },
                               reason: "Last time hurt, so go easy today. Stop if it hurts again.")
        }

        switch exercise.mode {
        case .hold:
            let base = Int((last.map(\.holdSeconds).min() ?? 0).rounded())
            guard base > 0 else { return firstPlan(for: exercise, profile: profile) }
            if pain {
                return SessionPlan(exerciseID: exercise.id, sets: 2, targetSeconds: max(10, base / 2),
                                   reason: "Last time hurt, so go easy today. Stop if it hurts again.")
            }
            if discomfort {
                return SessionPlan(exerciseID: exercise.id, sets: sets, targetSeconds: base,
                                   reason: "Same as last time, since something felt off.")
            }
            return SessionPlan(exerciseID: exercise.id, sets: sets, targetSeconds: min(maxHold, base + holdStep),
                               reason: "You held \(base) s every set last time. Add \(holdStep) seconds.")

        case .reps:
            let base = last.map(\.reps).min() ?? 0
            guard base > 0 else { return firstPlan(for: exercise, profile: profile) }
            let reps = last.reduce(0) { $0 + $1.reps }
            let clean = last.reduce(0) { $0 + $1.cleanReps }
            let cleanRate = reps > 0 ? Double(clean) / Double(reps) : 0

            if pain {
                return SessionPlan(exerciseID: exercise.id, sets: 2, targetReps: max(3, base - 2),
                                   reason: "Last time hurt, so go easy today. Stop if it hurts again.")
            }
            if discomfort {
                return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: base,
                                   reason: "Same as last time, since something felt off.")
            }
            if cleanRate < 0.8 {
                let worst = topFault(in: last, exercise: exercise)
                let focus = worst.map { "Keep the reps and fix one thing: \($0.lowercased())." }
                    ?? "Keep the reps and make every one clean."
                return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: base, reason: focus)
            }
            if base >= graduateReps, let harder = exercise.harder, library?[harder] != nil || library == nil {
                let name = library?[harder]?.name.lowercased() ?? harder
                return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: base,
                                   reason: "\(base) clean reps a set: you're ready to try \(name).",
                                   tryHarder: harder)
            }
            // Past the graduation point with nowhere harder to go: keep what they can do.
            let target = base >= graduateReps ? base : base + 1
            return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: target,
                               reason: target > base
                                   ? "Every set was clean last time. One more rep per set."
                                   : "Keep it at \(base) and own every rep.")
        }
    }

    public static func firstPlan(for exercise: ExerciseSpec) -> SessionPlan {
        switch exercise.mode {
        case .reps:
            return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: startReps,
                               reason: "A first target. Stop a set early if your form slips.")
        case .hold:
            return SessionPlan(exerciseID: exercise.id, sets: sets,
                               targetSeconds: Int(exercise.hold?.targetSeconds ?? 20),
                               reason: "A first target. Come out early if your form slips.")
        }
    }

    /// The title of the fault that fired most last session.
    static func topFault(in records: [SetRecord], exercise: ExerciseSpec) -> String? {
        var totals: [String: Int] = [:]
        for r in records { for (id, n) in r.faults { totals[id, default: 0] += n } }
        guard let top = totals.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }) else {
            return nil
        }
        return exercise.faults.first { $0.id == top.key }?.title
    }
}
