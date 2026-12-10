import Foundation

/// Times a static hold, with a short grace period so a wobble doesn't end it.
struct HoldTracker: Sendable {
    let spec: HoldSpec
    /// Seconds the conditions may fail before the hold ends.
    var grace: Double = 0.6

    private(set) var inPose = false
    private(set) var seconds = 0.0
    private(set) var longestHold = 0.0
    private var lastTime: Double?
    private var failingSince: Double?
    private var targetAnnounced = false

    init(spec: HoldSpec) {
        self.spec = spec
    }

    mutating func update(conditionsMet: Bool, at time: Double) -> [FormEvent] {
        defer { lastTime = time }
        var events: [FormEvent] = []
        let dt = lastTime.map { max(0, time - $0) } ?? 0

        if inPose {
            seconds += dt
            if conditionsMet {
                failingSince = nil
            } else {
                let since = failingSince ?? time
                failingSince = since
                if time - since > grace {
                    // The hold ended when the person left the pose, not when the grace ran out.
                    seconds = max(0, seconds - (time - since))
                    inPose = false
                    longestHold = max(longestHold, seconds)
                    events.append(.holdEnded(seconds: seconds))
                    failingSince = nil
                }
            }
            if inPose, let target = spec.targetSeconds, !targetAnnounced, seconds >= target {
                targetAnnounced = true
                events.append(.holdTargetReached(seconds: seconds))
            }
        } else if conditionsMet {
            inPose = true
            seconds = 0
            targetAnnounced = false
            events.append(.holdStarted(time))
        }
        return events
    }

    /// Pauses timing across a tracking gap.
    mutating func pause() {
        lastTime = nil
    }
}
