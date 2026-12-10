import Foundation

/// The 1€ filter (Casiez et al., CHI 2012): smooths jitter when still and adds little lag
/// when moving fast. The same filter MediaPipe uses for landmark smoothing.
public struct OneEuroFilter: Sendable {
    public var minCutoff: Double
    public var beta: Double
    public var derivativeCutoff: Double

    private var lastValue: Double?
    private var lastDerivative = 0.0
    private var lastTime: Double?

    public init(minCutoff: Double = 1.5, beta: Double = 2.0, derivativeCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.derivativeCutoff = derivativeCutoff
    }

    public mutating func filter(_ value: Double, at time: Double) -> Double {
        guard let previous = lastValue, let previousTime = lastTime else {
            lastValue = value
            lastTime = time
            return value
        }
        let dt = time - previousTime
        guard dt > 0 else { return previous }
        let derivative = (value - previous) / dt
        let smoothedDerivative = Self.alpha(derivativeCutoff, dt) * derivative
            + (1 - Self.alpha(derivativeCutoff, dt)) * lastDerivative
        let cutoff = minCutoff + beta * abs(smoothedDerivative)
        let a = Self.alpha(cutoff, dt)
        let result = a * value + (1 - a) * previous
        lastValue = result
        lastDerivative = smoothedDerivative
        lastTime = time
        return result
    }

    public mutating func reset() {
        lastValue = nil
        lastTime = nil
        lastDerivative = 0
    }

    static func alpha(_ cutoff: Double, _ dt: Double) -> Double {
        let tau = 1 / (2 * Double.pi * cutoff)
        return 1 / (1 + tau / dt)
    }
}

/// Smooths every keypoint with its own pair of 1€ filters.
struct KeypointSmoother: Sendable {
    var minCutoff: Double
    var beta: Double
    /// A joint unseen for longer than this restarts its filter instead of gliding.
    var resetAfter: Double = 0.5

    private struct Entry: Sendable {
        var x: OneEuroFilter
        var y: OneEuroFilter
        var lastSeen: Double
    }

    private var filters: [Joint: Entry] = [:]

    init(minCutoff: Double, beta: Double) {
        self.minCutoff = minCutoff
        self.beta = beta
    }

    mutating func smooth(_ frame: PoseFrame) -> PoseFrame {
        var out = frame
        for (joint, keypoint) in frame.keypoints {
            var entry = filters[joint] ?? Entry(x: OneEuroFilter(minCutoff: minCutoff, beta: beta),
                                                y: OneEuroFilter(minCutoff: minCutoff, beta: beta),
                                                lastSeen: frame.timestamp)
            if frame.timestamp - entry.lastSeen > resetAfter {
                entry.x.reset()
                entry.y.reset()
            }
            let x = entry.x.filter(keypoint.position.x, at: frame.timestamp)
            let y = entry.y.filter(keypoint.position.y, at: frame.timestamp)
            entry.lastSeen = frame.timestamp
            filters[joint] = entry
            out.keypoints[joint] = Keypoint(x: x, y: y, confidence: keypoint.confidence)
        }
        return out
    }

    mutating func reset() { filters.removeAll() }
}
