import Foundation

/// Rolling p50/p95 per pipeline stage, for the on-device latency HUD.
struct LatencyMonitor {
    struct Snapshot: Equatable {
        var fps: Double = .nan
        var poseP50: Double = .nan, poseP95: Double = .nan
        var engineP95: Double = .nan
        var hopP95: Double = .nan
        var totalP50: Double = .nan, totalP95: Double = .nan

        /// Budgets from docs/ARCHITECTURE.md.
        static let poseBudget = 30.0
        static let engineBudget = 2.0
        /// Part of the 16 ms result-to-overlay budget.
        static let hopBudget = 8.0
        static let totalBudget = 64.0 // glass-to-glass 80 ms minus ~16 ms display
    }

    private var pose = Ring(capacity: 120)
    private var engine = Ring(capacity: 120)
    private var hop = Ring(capacity: 120)
    private var total = Ring(capacity: 120)
    private var frameTimes = Ring(capacity: 60)

    mutating func record(_ t: FrameTimings, at time: TimeInterval) {
        pose.append(t.captureToDelivery + t.pose)
        engine.append(t.engine)
        hop.append(t.hop)
        total.append(t.total)
        frameTimes.append(time)
    }

    func snapshot() -> Snapshot {
        var s = Snapshot()
        let times = frameTimes.values
        if times.count > 1, let first = times.min(), let last = times.max(), last > first {
            // fps stays NaN until two frames exist.
            s.fps = Double(times.count - 1) / (last - first)
        }
        s.poseP50 = pose.percentile(0.5)
        s.poseP95 = pose.percentile(0.95)
        s.engineP95 = engine.percentile(0.95)
        s.hopP95 = hop.percentile(0.95)
        s.totalP50 = total.percentile(0.5)
        s.totalP95 = total.percentile(0.95)
        return s
    }

    private struct Ring {
        let capacity: Int
        private(set) var values: [Double] = []
        private var next = 0

        init(capacity: Int) {
            self.capacity = capacity
            values.reserveCapacity(capacity)
        }

        mutating func append(_ v: Double) {
            if values.count < capacity {
                values.append(v)
            } else {
                values[next] = v
            }
            next = (next + 1) % capacity
        }

        func percentile(_ p: Double) -> Double {
            // No data is not a pass: NaN fails every budget comparison and shows as a dash.
            guard !values.isEmpty else { return .nan }
            let sorted = values.sorted()
            let index = min(sorted.count - 1, Int((Double(sorted.count - 1) * p).rounded()))
            return sorted[index]
        }
    }
}
