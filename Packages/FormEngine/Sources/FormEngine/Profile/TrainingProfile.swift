import Foundation

/// What someone trains with. A mat is nice to have, never required; bars unlock exercises.
public enum Equipment: String, Codable, Sendable, CaseIterable, Hashable {
    case pullUpBar, dipBars, mat
}

/// What the person told us in four taps on day one. Feeds Progression's first targets, the first
/// session and Today. Stored on the phone only.
public struct TrainingProfile: Codable, Sendable, Equatable {
    public enum Goal: String, Codable, Sendable, CaseIterable { case strength, mobility, both }
    public enum Level: String, Codable, Sendable, CaseIterable { case new, regular, advanced }
    public enum Focus: String, Codable, Sendable, CaseIterable { case lower, upper, core, fullBody }

    public var goal: Goal
    public var level: Level
    public var daysPerWeek: Int
    public var focus: Focus
    /// First name, optional, used only in spoken praise ("Nice, Sam."). Stored on the phone only.
    public var name: String?
    /// What they have. Nil in profiles saved before the equipment question: show everything.
    public var equipment: Set<Equipment>?

    public static let dayChoices = [2, 3, 4, 5]

    public init(goal: Goal, level: Level, daysPerWeek: Int, focus: Focus, name: String? = nil,
                equipment: Set<Equipment>? = nil) {
        self.goal = goal
        self.level = level
        self.daysPerWeek = min(max(daysPerWeek, 1), 7)
        self.focus = focus
        self.name = Self.cleanName(name)
        self.equipment = equipment
    }

    /// First word only, letters kept, at most 20 characters, capitalised; empty becomes nil.
    public static func cleanName(_ raw: String?) -> String? {
        guard let first = raw?.split(whereSeparator: { $0.isWhitespace }).first else { return nil }
        let letters = String(first.filter { $0.isLetter || $0 == "-" || $0 == "'" }.prefix(20))
        return letters.isEmpty ? nil : letters.prefix(1).uppercased() + letters.dropFirst()
    }

    /// First rep target before there is any history.
    public var startReps: Int {
        switch level {
        case .new: return 6
        case .regular: return Progression.startReps
        case .advanced: return 12
        }
    }

    /// First hold target in seconds, from the spec's own target.
    public func startSeconds(for spec: ExerciseSpec) -> Int {
        let base = Int(spec.hold?.targetSeconds ?? 20)
        switch level {
        case .new: return max(10, base * 2 / 3)
        case .regular: return base
        case .advanced: return base + 10
        }
    }

    /// "Build strength · 3 days a week", for Home and Settings.
    public var summary: String {
        let g: String
        switch goal {
        case .strength: g = "Build strength"
        case .mobility: g = "Move better"
        case .both: g = "Strength and mobility"
        }
        return "\(g) · \(daysPerWeek) days a week"
    }
}

extension FirstSession {
    /// About how long the session takes ("about 12 minutes"): 3 s a rep (or the hold) plus 20 s to get
    /// in position per set, 60 s rest between sets and between exercises, to the nearest minute.
    public static func estimatedMinutes(_ plans: [SessionPlan]) -> Int {
        var seconds = 0.0
        for plan in plans {
            let work = Double(plan.targetReps.map { $0 * 3 } ?? plan.targetSeconds ?? 30)
            seconds += Double(plan.sets) * (work + 20)
            seconds += Double(max(0, plan.sets - 1)) * 60
        }
        seconds += Double(max(0, plans.count - 1)) * 60
        return max(1, Int((seconds / 60).rounded()))
    }
}

/// The guided first session: three exercises, two sets each, chosen from the person's answers.
/// Only the five exercises on the validation path, so every one has a ghost coach and tested specs.
public enum FirstSession {
    public static let sets = 2

    public static func exerciseIDs(for profile: TrainingProfile) -> [String] {
        switch (profile.focus, profile.goal) {
        case (.lower, _): return ["squat", "lunge", "glute-bridge"]
        case (.upper, _): return ["push-up", "plank", "squat"]
        case (.core, _): return ["plank", "glute-bridge", "squat"]
        case (.fullBody, .mobility): return ["squat", "glute-bridge", "plank"]
        case (.fullBody, _): return ["squat", "push-up", "plank"]
        }
    }

    /// Plans for the first session; exercises missing from the library are skipped.
    public static func plans(for profile: TrainingProfile, library: ExerciseLibrary) -> [SessionPlan] {
        exerciseIDs(for: profile).compactMap { id in
            guard let spec = library[id] else { return nil }
            return Progression.firstPlan(for: spec, profile: profile, sets: sets)
        }
    }
}

extension Progression {
    /// The first plan, shaped by the person's level when we know it.
    public static func firstPlan(for exercise: ExerciseSpec, profile: TrainingProfile?, sets: Int = Progression.sets) -> SessionPlan {
        guard let profile else {
            var plan = firstPlan(for: exercise)
            plan.sets = sets
            return plan
        }
        switch exercise.mode {
        case .reps:
            return SessionPlan(exerciseID: exercise.id, sets: sets, targetReps: profile.startReps,
                               reason: "A first target for your level. Stop a set early if your form slips.")
        case .hold:
            return SessionPlan(exerciseID: exercise.id, sets: sets, targetSeconds: profile.startSeconds(for: exercise),
                               reason: "A first target for your level. Come out early if your form slips.")
        }
    }
}

/// Training days in a row, at the person's own rhythm: a rest day doesn't break it, only a gap
/// longer than their schedule allows (3 days a week → up to 3 days between sessions).
public enum TrainingStreak {
    public static func current(trainingDays: [Date], daysPerWeek: Int, now: Date = Date(),
                               calendar: Calendar = .current) -> Int {
        let days = Set(trainingDays.map { calendar.startOfDay(for: $0) }).sorted(by: >)
        guard let last = days.first else { return 0 }
        let allowed = maxGap(daysPerWeek: daysPerWeek)
        let today = calendar.startOfDay(for: now)
        guard gap(last, today, calendar) <= allowed else { return 0 }
        var streak = 1
        for (newer, older) in zip(days, days.dropFirst()) {
            guard gap(older, newer, calendar) <= allowed else { break }
            streak += 1
        }
        return streak
    }

    /// Most days allowed between two sessions: 7 / days a week, rounded up.
    public static func maxGap(daysPerWeek: Int) -> Int {
        let d = max(1, min(daysPerWeek, 7))
        return Int((7.0 / Double(d)).rounded(.up))
    }

    static func gap(_ a: Date, _ b: Date, _ calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }
}
