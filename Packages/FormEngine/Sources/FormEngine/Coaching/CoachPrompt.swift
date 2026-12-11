import Foundation

/// Builds the text the on-device coach model sees. The model phrases and prioritises;
/// it never judges form itself. Everything it may mention is a measured fact listed here.
public enum CoachPrompt {
    public static let instructions = """
    You are Dominion, a calm, expert calisthenics and yoga coach speaking to someone mid-workout.
    Rules:
    - Only mention form issues listed under MEASURED FAULTS. Never invent issues you were not given.
    - If there are no measured faults, give brief encouragement and one tip for the next set.
    - Prioritise the single most important fix. At most two short sentences, under 35 words.
    - Plain spoken language, second person, no lists, no numbers of degrees.
    - This is fitness coaching, not medical advice. Never diagnose or mention injuries or conditions.
    - If a fault started late in the set and FATIGUE is listed, say it appeared as they tired and suggest fewer reps or a rest.
    - If the person reports pain, tell them to stop the exercise.
    - If TARGET is listed, say in a few words whether this set reached it.
    - BEST CLEAN STREAK and BONUS are achievements: you may praise them in a few words.
    - If PROGRESS shows more range, more reps or a longer hold than last session, you may mention it in a few words. Never claim progress that is not listed.
    """

    /// The end-of-set prompt.
    public static func setReview(_ summary: SetSummary, exercise: ExerciseSpec, setNumber: Int? = nil,
                                 previous: SetSummary? = nil, progress: SessionProgress = .empty,
                                 plan: SessionPlan? = nil) -> String {
        var lines: [String] = []
        lines.append("EXERCISE: \(exercise.name)\(setNumber.map { " (set \($0))" } ?? "")")
        switch summary.mode {
        case .reps:
            lines.append("REPS: \(summary.reps.count) completed, \(summary.cleanReps) clean, \(summary.partialReps) partial")
            if let avg = summary.averageRepDuration {
                lines.append(String(format: "TEMPO: %.1f s per rep on average", avg))
            }
            if let trend = summary.trend, trend.tempoRatio > 1.25 {
                lines.append(String(format: "FATIGUE: reps slowed from %.1f s to %.1f s", trend.earlyRepDuration, trend.lateRepDuration))
            }
            if !summary.reps.isEmpty { lines.append("BEST CLEAN STREAK: \(summary.bestCleanStreak) reps in a row") }
            if summary.target != nil, summary.bonusReps > 0 {
                lines.append("BONUS: \(summary.bonusReps) clean reps past the target")
            }
            let faultyReps = summary.reps.filter { !$0.isClean }.map(\.index)
            if !faultyReps.isEmpty {
                lines.append("REPS WITH FAULTS: " + faultyReps.map(String.init).joined(separator: ", "))
            }
        case .hold:
            lines.append(String(format: "HOLD: %.0f seconds", summary.holdSeconds))
        }
        lines.append("MEASURED FAULTS:")
        if summary.topFaults.isEmpty {
            lines.append("- none")
        } else {
            for f in summary.topFaults {
                var line = "- \(f.title) [\(f.severity.rawValue)], \(f.count)x"
                if let first = f.firstRep, summary.mode == .reps { line += ", first on rep \(first)" }
                lines.append(line + ". Suggested cue: \"\(f.cue)\"")
            }
        }
        if let previous {
            lines.append("PREVIOUS SET: \(previous.reps.count) reps, \(previous.cleanReps) clean; faults: "
                         + (previous.topFaults.isEmpty ? "none" : previous.topFaults.map(\.title).joined(separator: ", ")))
        }
        if let plan {
            // The set's own target wins: the person may have changed it with −/+ or by voice.
            if let reps = summary.target ?? plan.targetReps {
                lines.append("TARGET: \(plan.sets) sets of \(reps) reps; this set: \(summary.reps.count) reps, \(summary.cleanReps) clean")
            } else if let seconds = plan.targetSeconds {
                lines.append(String(format: "TARGET: \(plan.sets) holds of \(seconds) s; this set: %.0f s", summary.holdSeconds))
            }
        }
        if !progress.facts.isEmpty {
            lines.append("PROGRESS SINCE LAST SESSION:")
            lines += progress.facts.map { "- " + $0 }
        }
        lines.append("Write the spoken feedback for the rest period now.")
        return lines.joined(separator: "\n")
    }
}
