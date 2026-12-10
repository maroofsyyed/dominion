import Foundation

/// Judges every pose frame against one exercise spec: counts reps or times holds, and
/// emits fault events with measured numbers. Deterministic and allocation-light so it
/// runs well inside the per-frame budget.
///
/// Not thread-safe: feed frames from a single queue.
public final class FormEngine {
    public struct Configuration: Sendable {
        /// Smooth keypoints with a 1€ filter before measuring.
        public var smoothing: Bool = true
        public var smoothingMinCutoff: Double = 1.5
        public var smoothingBeta: Double = 2.0
        /// Seconds of missing required points before tracking counts as lost.
        public var trackingLostAfter: Double = 0.5

        public init() {}
    }

    public let spec: ExerciseSpec
    public let configuration: Configuration

    public var repCount: Int { repCounter?.count ?? 0 }

    private let evaluator: MetricEvaluator
    private var smoother: KeypointSmoother?
    private var repCounter: RepCounter?
    private var holdTracker: HoldTracker?
    private var faults: [FaultTracker]
    private var missingSince: Double?
    private var trackingLost = false

    public init(spec: ExerciseSpec, configuration: Configuration = Configuration()) {
        self.spec = spec
        self.configuration = configuration
        self.evaluator = MetricEvaluator(minConfidence: spec.minConfidence ?? 0.3)
        self.faults = spec.faults.map { FaultTracker(spec: $0, repScoped: spec.mode == .reps) }
        reset()
    }

    public func reset() {
        smoother = configuration.smoothing
            ? KeypointSmoother(minCutoff: configuration.smoothingMinCutoff, beta: configuration.smoothingBeta)
            : nil
        repCounter = spec.reps.map(RepCounter.init(spec:))
        holdTracker = spec.hold.map(HoldTracker.init(spec:))
        faults = spec.faults.map { FaultTracker(spec: $0, repScoped: spec.mode == .reps) }
        missingSince = nil
        trackingLost = false
    }

    public func process(_ frame: PoseFrame) -> FrameResult {
        let t = frame.timestamp
        let measured = smoother?.smooth(frame) ?? frame
        let metrics = evaluator.evaluate(spec.metrics, in: measured)
        var events: [FormEvent] = []

        // 1. Tracking: stay silent unless we can see what we need to judge.
        let missing = spec.requiredMetrics.filter { metrics[$0] == nil }
        if !missing.isEmpty {
            let since = missingSince ?? t
            missingSince = since
            holdTracker?.pause()
            for i in faults.indices { _ = faults[i].update(value: nil, applicable: false, at: t) }
            let tracking: TrackingState
            if t - since >= configuration.trackingLostAfter {
                if !trackingLost {
                    trackingLost = true
                    events.append(.trackingLost(missingMetrics: missing))
                }
                tracking = .lost(missingMetrics: missing)
            } else {
                tracking = .uncertain
            }
            return result(t, tracking, metrics, inPosition: false, events)
        }
        missingSince = nil
        if trackingLost {
            trackingLost = false
            events.append(.trackingRecovered)
        }

        // 2. Position gate (rep exercises) or hold conditions.
        var inPosition = true
        if let reps = spec.reps {
            inPosition = (reps.gate ?? []).allSatisfy { c in metrics[c.metric].map(c.isSatisfied) ?? false }
            if inPosition, var counter = repCounter, let value = metrics[reps.metric] {
                let event = counter.update(value: value, at: t)
                repCounter = counter
                events += handle(event, at: t)
            }
        }
        if let hold = spec.hold, var tracker = holdTracker {
            inPosition = hold.conditions.allSatisfy { c in metrics[c.metric].map(c.isSatisfied) ?? false }
            events += tracker.update(conditionsMet: inPosition, at: t)
            holdTracker = tracker
            if case .holdEnded = events.last {
                for i in faults.indices { faults[i].startNewCycle() }
            }
        }

        // 3. Faults.
        let phase = repCounter?.phase
        let judging: Bool
        if spec.mode == .reps {
            judging = inPosition && phase != .setup
        } else {
            judging = holdTracker?.inPose ?? false
        }
        for i in faults.indices {
            let fault = faults[i].spec
            var applicable = judging
            if applicable, let phase {
                applicable = (fault.phases ?? [.start, .moving, .peak, .returning]).contains(phase)
            }
            if let hit = faults[i].update(value: metrics[fault.metric], applicable: applicable, at: t) {
                events.append(.fault(FaultEvent(
                    faultID: fault.id, title: fault.title, cue: fault.cue, severity: fault.severity,
                    metric: fault.metric, value: hit.value, threshold: hit.threshold,
                    repIndex: spec.mode == .reps ? repCount + 1 : nil, timestamp: t)))
            }
        }

        return result(t, .tracking, metrics, inPosition: inPosition, events)
    }

    // MARK: - Private

    private func handle(_ event: RepCounter.Event?, at t: Double) -> [FormEvent] {
        guard let event else { return [] }
        switch event {
        case .began, .reachedPeak:
            // Faults seen in the start position belong to the rep that is starting, so keep them.
            return []
        case let .completed(duration, timeToPeak, extremeValue):
            let summary = RepSummary(index: repCount, duration: duration, timeToPeak: timeToPeak,
                                     extremeValue: extremeValue, faults: faults.compactMap(\.occurrence),
                                     timestamp: t)
            for i in faults.indices { faults[i].startNewCycle() }
            return [.repCompleted(summary)]
        case let .partial(progress, extremeValue):
            for i in faults.indices { faults[i].startNewCycle() }
            return [.partialRep(PartialRep(progress: progress, extremeValue: extremeValue,
                                           cue: spec.reps?.partialCue, timestamp: t))]
        }
    }

    private func result(_ t: Double, _ tracking: TrackingState, _ metrics: [String: Double],
                        inPosition: Bool, _ events: [FormEvent]) -> FrameResult {
        FrameResult(timestamp: t, tracking: tracking, metrics: metrics, inPosition: inPosition,
                    phase: repCounter?.phase, repCount: repCount,
                    holdSeconds: holdTracker?.inPose == true ? (holdTracker?.seconds ?? 0) : 0,
                    activeFaults: faults.filter(\.isActive).map(\.spec.id), events: events)
    }
}

extension FormEngine {
    /// Runs a whole recorded trace through a fresh engine and returns every event.
    public static func replay(_ frames: [PoseFrame], spec: ExerciseSpec,
                              configuration: Configuration = Configuration()) -> [FormEvent] {
        let engine = FormEngine(spec: spec, configuration: configuration)
        return frames.flatMap { engine.process($0).events }
    }
}
