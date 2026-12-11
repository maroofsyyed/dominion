import Foundation

/// Consecutive clean reps. A fault resets it the moment it fires, and a rep that finishes with a
/// fault counts as zero, so the flame on screen and the number in history always agree.
public struct CleanStreak: Sendable, Equatable {
    public private(set) var current = 0
    public private(set) var best = 0

    public init() {}

    public mutating func record(_ event: FormEvent) {
        switch event {
        case .fault:
            current = 0
        case let .repCompleted(rep):
            current = rep.isClean ? current + 1 : 0
            best = max(best, current)
        default:
            break
        }
    }
}

/// How a rep set runs against its target. Pure state, driven by engine events and the clock, so the
/// rules ("never end before the target", countdown, bonus reps) are tested here, not in the app.
///
/// - Before the target the set never ends on its own while reps keep coming: after 8 s idle the
///   coach says "Take a breath, N to go", and only 30 s idle (or "done") ends it.
/// - The last three reps are counted down: "3 left", "2 left", "Last one".
/// - At the target: a chime and "Target hit. Bonus reps?". Each clean rep past it is a bonus (+1, +2);
///   a rep with a fault doesn't count as one. The set ends 5 s after the last rep.
public struct SetFlow: Sendable, Equatable {
    public enum EndReason: String, Sendable, Equatable {
        /// "Done", or the end-set button.
        case done
        /// 30 s without a rep before the target.
        case idle
        /// 5 s after the last rep past the target.
        case bonusWindow
    }

    /// What the coach should say or play. The app maps each to speech, a chime and a haptic.
    public enum Line: Sendable, Equatable {
        /// An ordinary rep, counted out loud.
        case count(Int)
        /// "3 left", "2 left".
        case left(Int)
        case lastOne
        case targetHit
        /// A clean rep past the target: the n-th bonus.
        case bonus(Int)
        /// The first rep past the target with a fault: said once.
        case bonusNeedsClean
        /// After 8 s idle before the target.
        case breather(toGo: Int)
        case end(EndReason)

        /// The words to speak, or nil for a sound-only moment.
        public var spoken: String? {
            switch self {
            case let .count(n): return "\(n)"
            case let .left(n): return "\(n) left"
            case .lastOne: return "Last one"
            case .targetHit: return "Target hit. Bonus reps?"
            case let .bonus(n): return "Plus \(n)"
            case .bonusNeedsClean: return "Bonus reps count when they're clean."
            case let .breather(n): return "Take a breath. \(n) to go."
            case .end: return "Set done."
            }
        }
    }

    public static let breatherAfter: TimeInterval = 8
    public static let idleEndAfter: TimeInterval = 30
    public static let bonusWindow: TimeInterval = 5
    /// Targets the setup card and voice accept.
    public static let targetRange = 1...50

    public let target: Int
    public private(set) var reps = 0
    public private(set) var bonusReps = 0
    public private(set) var ended: EndReason?
    private var lastActivity: TimeInterval
    private var breatherSaid = false
    private var bonusHintSaid = false

    public init(target: Int, startedAt: TimeInterval) {
        self.target = min(max(target, Self.targetRange.lowerBound), Self.targetRange.upperBound)
        self.lastActivity = startedAt
    }

    public var reachedTarget: Bool { reps >= target }
    public var repsToGo: Int { max(0, target - reps) }

    /// The big counter: reps up to the target, then "+1", "+2" for bonus reps.
    public var counterText: String {
        guard reachedTarget else { return "\(reps)" }
        // Past the target only clean reps count: a faulty one leaves the counter where it was.
        return bonusReps > 0 ? "+\(bonusReps)" : "\(target)"
    }

    /// Feed every engine event. Returns what to say, in order.
    public mutating func process(_ events: [FormEvent], at now: TimeInterval) -> [Line] {
        guard ended == nil else { return [] }
        var lines: [Line] = []
        for event in events {
            switch event {
            case let .repCompleted(rep):
                lastActivity = now
                breatherSaid = false
                if reachedTarget {
                    reps += 1
                    if rep.isClean {
                        bonusReps += 1
                        lines.append(.bonus(bonusReps))
                    } else if !bonusHintSaid {
                        bonusHintSaid = true
                        lines.append(.bonusNeedsClean)
                    }
                    continue
                }
                reps += 1
                switch target - reps {
                case 0: lines.append(.targetHit)
                case 1: lines.append(.lastOne)
                case 2, 3: lines.append(.left(target - reps))
                default: lines.append(.count(reps))
                }
            case .partialRep:
                // Still working: a rep that fell short is effort, not idling.
                lastActivity = now
                breatherSaid = false
            default:
                break
            }
        }
        return lines + tick(at: now)
    }

    /// Call on every frame (or a timer) so idle rules fire without new events.
    public mutating func tick(at now: TimeInterval) -> [Line] {
        guard ended == nil else { return [] }
        let idle = now - lastActivity
        if reachedTarget {
            if idle >= Self.bonusWindow { return [end(.bonusWindow)] }
            return []
        }
        // Before the first rep the person may still be settling in: no prompts, no automatic end.
        guard reps > 0 else { return [] }
        if idle >= Self.idleEndAfter { return [end(.idle)] }
        if idle >= Self.breatherAfter, !breatherSaid {
            breatherSaid = true
            return [.breather(toGo: repsToGo)]
        }
        return []
    }

    /// "Done" or the end-set button. Returns nil if the set already ended.
    public mutating func finish() -> Line? {
        guard ended == nil else { return nil }
        return end(.done)
    }

    private mutating func end(_ reason: EndReason) -> Line {
        ended = reason
        return .end(reason)
    }
}

/// "Twelve reps", "aim for 15", "target ten": a rep target said out loud. Needs "rep(s)" after the
/// number or "aim"/"target" before it, so counting along ("eleven, twelve") never changes the target.
public enum RepTarget {
    static let units: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
        "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
        "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    static let tens: [String: Int] = ["twenty": 20, "thirty": 30, "forty": 40, "fifty": 50]

    /// `isFinal` false for a partial transcript: a number anchored only by "aim"/"target" in front
    /// counts only once another word follows it, so "aim for twenty…" doesn't fire 20 before "five".
    public static func parse(_ text: String, isFinal: Bool = true) -> Int? {
        let words = text.lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        var found: Int?
        var i = 0
        while i < words.count {
            guard let (value, length) = number(at: i, in: words) else {
                i += 1
                continue
            }
            let after = i + length < words.count ? words[i + length] : ""
            let before = i > 0 ? words[i - 1] : ""
            let beforeTwo = i > 1 ? words[i - 2] : ""
            let suffixed = after == "reps" || after == "rep" || after == "repetitions"
            let prefixed = ["aim", "target"].contains(before) || (before == "for" && beforeTwo == "aim")
            let ended = isFinal || i + length < words.count
            if suffixed || (prefixed && ended), SetFlow.targetRange.contains(value) { found = value }   // the last one wins
            i += length
        }
        return found
    }

    /// A number written as digits, one word, or "twenty five".
    private static func number(at i: Int, in words: [String]) -> (Int, Int)? {
        let w = words[i]
        // "one hundred", "two thousand": out of range, never the first word alone.
        if i + 1 < words.count, ["hundred", "thousand"].contains(words[i + 1]) { return (1000, 2) }
        if let n = Int(w) { return (n, 1) }
        if let n = units[w] { return (n, 1) }
        if let t = tens[w] {
            if i + 1 < words.count, let u = units[words[i + 1]], u < 10 { return (t + u, 2) }
            return (t, 1)
        }
        return nil
    }
}
