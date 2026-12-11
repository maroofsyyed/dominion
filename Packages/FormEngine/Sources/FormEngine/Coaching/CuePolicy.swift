import Foundation

/// Something to say to the person right now.
public struct Cue: Sendable, Equatable {
    public enum Kind: String, Sendable { case fault, partialRep, praise, tracking, holdTarget }

    public var text: String
    public var severity: Severity
    public var kind: Kind
    /// Fault id or another stable key, used to avoid nagging with the same line.
    public var key: String
    public var timestamp: TimeInterval
    /// The rep a fault cue belongs to.
    public var repIndex: Int? = nil
}

/// Decides which single cue, if any, to speak. A coach who talks constantly gets ignored,
/// so this is deliberately stingy: at most one correction per rep, one cue at a time, no repeats
/// within a cooldown, and safety cues always get through.
public struct CuePolicy: Sendable {
    /// Minimum seconds between any two non-critical cues.
    public var minGap: TimeInterval = 2.5
    /// Minimum seconds before the same non-critical cue repeats.
    public var repeatCooldown: TimeInterval = 10
    /// Minimum seconds before the same critical cue repeats.
    public var criticalRepeatCooldown: TimeInterval = 3
    /// Praise after this many clean reps in a row. Nil turns praise off.
    public var praiseEvery: Int? = 5
    /// The person's first name, for praise only ("Nice, Sam. 5 clean reps in a row."), never corrections.
    public var name: String?

    private var lastCueTime: TimeInterval?
    private var lastCorrectedRep: Int?
    private var lastSaid: [String: TimeInterval] = [:]
    private var cleanStreak = 0

    /// The one line used everywhere for lost tracking, spoken and on screen.
    public static let trackingLostLine = "Step back so I can see your whole body."

    public init() {}

    public mutating func consider(_ events: [FormEvent], at time: TimeInterval) -> Cue? {
        var candidates: [Cue] = []
        for event in events {
            switch event {
            case let .fault(f):
                candidates.append(Cue(text: f.cue, severity: f.severity, kind: .fault, key: f.faultID,
                                      timestamp: time, repIndex: f.repIndex))
            case let .partialRep(p):
                cleanStreak = 0
                candidates.append(Cue(text: p.cue ?? "Use your full range of motion.", severity: .warning,
                                      kind: .partialRep, key: "partial", timestamp: time))
            case let .repCompleted(rep):
                if rep.isClean {
                    cleanStreak += 1
                    if let every = praiseEvery, cleanStreak % every == 0 {
                        candidates.append(Cue(text: "Nice\(name.map { ", \($0)" } ?? ""). \(cleanStreak) clean reps in a row.", severity: .info,
                                              kind: .praise, key: "praise", timestamp: time))
                    }
                } else {
                    cleanStreak = 0
                }
            case .trackingLost:
                candidates.append(Cue(text: CuePolicy.trackingLostLine,
                                      severity: .warning, kind: .tracking, key: "tracking", timestamp: time))
            case let .holdTargetReached(seconds):
                candidates.append(Cue(text: "\(Int(seconds.rounded())) seconds. Target reached, great hold.",
                                      severity: .info, kind: .holdTarget, key: "holdTarget", timestamp: time))
            case .holdStarted, .holdEnded, .trackingRecovered:
                break
            }
        }

        // Highest severity first; among equals, faults before other kinds.
        let ordered = candidates.sorted { a, b in
            if a.severity != b.severity { return a.severity > b.severity }
            return (a.kind == .fault ? 0 : 1) < (b.kind == .fault ? 0 : 1)
        }
        for cue in ordered where allowed(cue, at: time) {
            lastCueTime = time
            lastSaid[cue.key] = time
            if cue.kind == .fault, let rep = cue.repIndex { lastCorrectedRep = rep }
            return cue
        }
        return nil
    }

    private func allowed(_ cue: Cue, at time: TimeInterval) -> Bool {
        if cue.severity == .critical {
            return lastSaid[cue.key].map { time - $0 >= criticalRepeatCooldown } ?? true
        }
        if cue.kind == .fault, let rep = cue.repIndex, rep == lastCorrectedRep { return false }
        if let last = lastCueTime, time - last < minGap { return false }
        if let said = lastSaid[cue.key], time - said < repeatCooldown { return false }
        return true
    }
}
