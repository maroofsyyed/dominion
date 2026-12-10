import Foundation

/// A hysteresis state machine over one metric. Progress is 0 at `start` and 1 at `peak`.
public struct RepCounter: Sendable {
    public enum Event: Sendable, Equatable {
        /// Left the start position: a new rep attempt began.
        case began
        case reachedPeak
        case completed(duration: Double, timeToPeak: Double, extremeValue: Double)
        case partial(progress: Double, extremeValue: Double)
    }

    public let spec: RepSpec
    /// Progress needed to count as having left the start position.
    public var leaveStart = 0.15
    /// Progress a turned-back attempt needs to be reported as a partial rep.
    public var partialThreshold = 0.35
    /// Progress below which the rep is considered to have left the peak.
    public var leavePeak = 0.85

    public private(set) var phase: RepPhase = .setup
    public private(set) var count = 0

    private var lastStartTime: Double?
    private var peakTime: Double?
    private var maxProgress = 0.0
    private var extremeValue = 0.0

    public init(spec: RepSpec) {
        self.spec = spec
    }

    public func progress(of value: Double) -> Double {
        (value - spec.start) / (spec.peak - spec.start)
    }

    public mutating func update(value: Double, at time: Double) -> Event? {
        let p = progress(of: value)
        switch phase {
        case .setup:
            if p <= 0 {
                phase = .start
                lastStartTime = time
            }
            return nil

        case .start:
            if p > leaveStart {
                phase = .moving
                maxProgress = p
                extremeValue = value
                peakTime = nil
                return .began
            }
            if p <= 0 { lastStartTime = time }
            return nil

        case .moving:
            track(p, value)
            if p >= 1 {
                phase = .peak
                peakTime = time
                return .reachedPeak
            }
            if p <= 0 {
                phase = .start
                let reached = maxProgress
                lastStartTime = time
                return reached >= partialThreshold ? .partial(progress: min(reached, 1), extremeValue: extremeValue) : nil
            }
            return nil

        case .peak:
            track(p, value)
            if p < leavePeak { phase = .returning }
            return nil

        case .returning:
            track(p, value)
            if p >= 1 {
                phase = .peak
                return nil
            }
            if p <= 0 {
                phase = .start
                let began = lastStartTime ?? time
                let duration = time - began
                let toPeak = (peakTime ?? time) - began
                lastStartTime = time
                if duration >= (spec.minDuration ?? 0.4) {
                    count += 1
                    return .completed(duration: duration, timeToPeak: toPeak, extremeValue: extremeValue)
                }
            }
            return nil
        }
    }

    public mutating func reset() {
        phase = .setup
        count = 0
        lastStartTime = nil
        peakTime = nil
        maxProgress = 0
    }

    private mutating func track(_ p: Double, _ value: Double) {
        if p > maxProgress {
            maxProgress = p
            extremeValue = value
        }
    }
}
