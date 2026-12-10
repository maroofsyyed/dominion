import Foundation

/// Human labels for a recorded trace. Times are seconds from the start of the trace.
public struct TraceLabels: Codable, Sendable, Equatable {
    public struct Rep: Codable, Sendable, Equatable {
        public var start: Double
        public var end: Double
        /// Fault ids from the exercise spec that a coach saw in this rep.
        public var faults: [String]

        public init(start: Double, end: Double, faults: [String] = []) {
            self.start = start
            self.end = end
            self.faults = faults
        }
    }

    /// A stretch of a hold in which a coach saw a fault.
    public struct FaultWindow: Codable, Sendable, Equatable {
        public var start: Double
        public var end: Double
        public var fault: String

        public init(start: Double, end: Double, fault: String) {
            self.start = start
            self.end = end
            self.fault = fault
        }
    }

    public var reps: [Rep]
    public var faultWindows: [FaultWindow]
    /// Who labelled it, for audit.
    public var labeller: String?

    public init(reps: [Rep] = [], faultWindows: [FaultWindow] = [], labeller: String? = nil) {
        self.reps = reps
        self.faultWindows = faultWindows
        self.labeller = labeller
    }
}

/// Precision and recall for one fault.
public struct FaultScore: Sendable, Equatable {
    public var truePositives = 0
    public var falsePositives = 0
    public var falseNegatives = 0

    public var precision: Double? {
        let d = truePositives + falsePositives
        return d == 0 ? nil : Double(truePositives) / Double(d)
    }

    public var recall: Double? {
        let d = truePositives + falseNegatives
        return d == 0 ? nil : Double(truePositives) / Double(d)
    }
}

public struct EvalReport: Sendable, Equatable {
    public var exerciseID: String
    public var labelledReps: Int
    public var detectedReps: Int
    /// Labelled reps matched to a detected rep by time overlap.
    public var matchedReps: Int
    public var faults: [String: FaultScore]

    /// Readable summary for the console or a PR comment.
    public var text: String {
        var lines = ["\(exerciseID): reps \(detectedReps) detected / \(labelledReps) labelled, \(matchedReps) matched"]
        for (id, s) in faults.sorted(by: { $0.key < $1.key }) {
            let p = s.precision.map { String(format: "%.2f", $0) } ?? "n/a"
            let r = s.recall.map { String(format: "%.2f", $0) } ?? "n/a"
            lines.append("  \(id): precision \(p), recall \(r) (tp \(s.truePositives), fp \(s.falsePositives), fn \(s.falseNegatives))")
        }
        return lines.joined(separator: "\n")
    }

    /// True when every fault with data meets both targets and every labelled rep was found.
    public func meets(precision: Double, recall: Double) -> Bool {
        guard matchedReps == labelledReps, detectedReps == labelledReps else { return false }
        return faults.values.allSatisfy { ($0.precision ?? 1) >= precision && ($0.recall ?? 1) >= recall }
    }
}

/// Scores the engine against labelled recordings. This is how a spec earns `"status": "validated"`.
public enum FormEval {
    public static func evaluate(_ trace: PoseTrace, labels: TraceLabels, spec: ExerciseSpec,
                                configuration: FormEngine.Configuration = .init()) -> EvalReport {
        let events = FormEngine.replay(trace.poseFrames, spec: spec, configuration: configuration)
        var scores: [String: FaultScore] = [:]
        for fault in spec.faults { scores[fault.id] = FaultScore() }

        switch spec.mode {
        case .reps:
            let detected = events.compactMap { e -> RepSummary? in if case let .repCompleted(r) = e { return r }; return nil }
            var used = Set<Int>()
            var matched = 0
            for label in labels.reps {
                // Greedy: the unused detected rep with the most overlap.
                var best: (index: Int, overlap: Double)?
                for (i, rep) in detected.enumerated() where !used.contains(i) {
                    let overlap = min(label.end, rep.timestamp) - max(label.start, rep.timestamp - rep.duration)
                    if overlap > 0, overlap > (best?.overlap ?? 0) { best = (i, overlap) }
                }
                let found = Set(best.map { detected[$0.index].faults.map(\.id) } ?? [])
                if let best {
                    used.insert(best.index)
                    matched += 1
                }
                score(expected: Set(label.faults), found: found, into: &scores)
            }
            for (i, rep) in detected.enumerated() where !used.contains(i) {
                score(expected: [], found: Set(rep.faults.map(\.id)), into: &scores)
            }
            return EvalReport(exerciseID: spec.id, labelledReps: labels.reps.count, detectedReps: detected.count,
                              matchedReps: matched, faults: scores)

        case .hold:
            let faultEvents = events.compactMap { e -> FaultEvent? in if case let .fault(f) = e { return f }; return nil }
            var usedEvents = Set<Int>()
            for window in labels.faultWindows {
                let hit = faultEvents.indices.first { i in
                    !usedEvents.contains(i) && faultEvents[i].faultID == window.fault
                        && faultEvents[i].timestamp >= window.start && faultEvents[i].timestamp <= window.end
                }
                if let hit {
                    usedEvents.insert(hit)
                    scores[window.fault, default: FaultScore()].truePositives += 1
                } else {
                    scores[window.fault, default: FaultScore()].falseNegatives += 1
                }
            }
            for i in faultEvents.indices where !usedEvents.contains(i) {
                // A second event inside an already-matched window is not a false alarm.
                let id = faultEvents[i].faultID, t = faultEvents[i].timestamp
                if labels.faultWindows.contains(where: { $0.fault == id && t >= $0.start && t <= $0.end }) { continue }
                scores[id, default: FaultScore()].falsePositives += 1
            }
            return EvalReport(exerciseID: spec.id, labelledReps: 0, detectedReps: 0, matchedReps: 0, faults: scores)
        }
    }

    private static func score(expected: Set<String>, found: Set<String>, into scores: inout [String: FaultScore]) {
        for id in expected.union(found) {
            switch (expected.contains(id), found.contains(id)) {
            case (true, true): scores[id, default: FaultScore()].truePositives += 1
            case (false, true): scores[id, default: FaultScore()].falsePositives += 1
            case (true, false): scores[id, default: FaultScore()].falseNegatives += 1
            case (false, false): break
            }
        }
    }
}
