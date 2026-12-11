import Foundation

/// Rest between sets, spoken so the person never has to walk to the phone. Pure logic: the app
/// calls `announcement(at:)` a few times a second and speaks whatever it returns.
public struct RestTimer: Sendable, Equatable {
    /// Said with 10 s of rest left; the app pairs it with a firm haptic tap.
    public static let tenSecondLine = "10 seconds. Get set up."
    public var duration: Double
    private var said: Set<Int> = []

    public init(duration: Double) {
        self.duration = duration
    }

    /// 60 s after reps, 45 s after holds; 30 s more when reps slowed through the set or the person
    /// reported discomfort. Adapting rest to the set is part of coaching, not a setting.
    public static func suggested(for summary: SetSummary, pain: SafetyGuard.PainResponse? = nil) -> Double {
        var seconds: Double = summary.mode == .reps ? 60 : 45
        if let trend = summary.trend, trend.tempoRatio > 1.25 { seconds += 30 }
        if pain == .discomfort { seconds += 30 }
        return seconds
    }

    public func remaining(at elapsed: Double) -> Int {
        max(0, Int((duration - elapsed).rounded(.up)))
    }

    public func isDone(at elapsed: Double) -> Bool { elapsed >= duration }

    /// Adds (or with a negative value, removes) rest. Marks still ahead are spoken again; marks
    /// already passed stay silent.
    public mutating func add(_ seconds: Double, at elapsed: Double) {
        duration = max(elapsed + 5, duration + seconds)
        let left = duration - elapsed
        said = said.filter { $0 == Int.max }
        if left <= 30 { said.insert(30) }
        if left <= 10 { said.insert(10) }
    }

    /// The line to speak now, once each: the start, 30 s left (on long rests), 10 s left, and done.
    public mutating func announcement(at elapsed: Double) -> String? {
        let left = duration - elapsed
        func once(_ key: Int, _ line: String) -> String? {
            guard !said.contains(key) else { return nil }
            said.insert(key)
            return line
        }
        if left <= 0 { return once(0, "Next set.") }
        if !said.contains(Int.max) {
            said.insert(Int.max)
            // Don't also announce a mark we're already inside.
            if left <= 30 { said.insert(30) }
            if left <= 10 { said.insert(10) }
            return "Rest. \(Int(duration.rounded())) seconds."
        }
        if left <= 10 {
            said.insert(30)   // never say "30 seconds" after "10 seconds"
            return once(10, Self.tenSecondLine)
        }
        if left <= 30, duration >= 45 { return once(30, "30 seconds.") }
        return nil
    }
}
