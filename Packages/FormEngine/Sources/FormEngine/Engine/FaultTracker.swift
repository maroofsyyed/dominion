import Foundation

/// Debounces one fault: it becomes active after the violation lasts `minDuration`,
/// and fires at most once per cycle. In rep exercises a cycle is one rep; in holds the
/// fault can fire again once it has cleared.
struct FaultTracker: Sendable {
    let spec: FaultSpec
    let repScoped: Bool
    private(set) var isActive = false
    private var violationStart: Double?
    private var worst: Double?
    private var firedThisCycle = false

    init(spec: FaultSpec, repScoped: Bool) {
        self.spec = spec
        self.repScoped = repScoped
    }

    /// Returns the value and threshold the first time the fault becomes active this cycle.
    mutating func update(value: Double?, applicable: Bool, at time: Double) -> (value: Double, threshold: Double)? {
        guard applicable, let value, spec.isViolated(by: value) else {
            violationStart = nil
            isActive = false
            if !repScoped { firedThisCycle = false }
            return nil
        }
        let start = violationStart ?? time
        violationStart = start
        recordWorst(value)
        guard time - start >= (spec.minDuration ?? 0.2) else { return nil }
        isActive = true
        guard !firedThisCycle else { return nil }
        firedThisCycle = true
        return (value, spec.threshold(for: value) ?? value)
    }

    /// The worst value seen this cycle, if the fault fired.
    var occurrence: FaultOccurrence? {
        guard firedThisCycle, let worst else { return nil }
        return FaultOccurrence(id: spec.id, title: spec.title, severity: spec.severity, worstValue: worst)
    }

    mutating func startNewCycle() {
        firedThisCycle = false
        worst = nil
    }

    private mutating func recordWorst(_ value: Double) {
        guard let current = worst else {
            worst = value
            return
        }
        // Faults with an upper bound get worse upward; faults with only a lower bound, downward.
        if let above = spec.above, value > above {
            worst = max(current, value)
        } else {
            worst = min(current, value)
        }
    }
}
