import Foundation

extension FaultScore {
    mutating func add(_ other: FaultScore) {
        truePositives += other.truePositives
        falsePositives += other.falsePositives
        falseNegatives += other.falseNegatives
    }
}

extension EvalReport {
    /// Adds another recording's report for the same exercise.
    public mutating func merge(_ other: EvalReport) {
        labelledReps += other.labelledReps
        detectedReps += other.detectedReps
        matchedReps += other.matchedReps
        for (id, score) in other.faults {
            faults[id, default: FaultScore()].add(score)
        }
    }
}

/// Scores a folder of recordings, per exercise. This is the gate a spec passes before it is
/// marked `"status": "validated"`, and the regression check every threshold change runs against.
public struct EvalSuite: Sendable {
    public struct ExerciseResult: Sendable, Equatable {
        public var exerciseID: String
        public var recordings = 0
        /// Recordings that carried labels (scripted or hand-labelled).
        public var labelledRecordings = 0
        /// Scripted rep recordings, and how many of them the engine counted exactly.
        public var countedRecordings = 0
        public var exactCounts = 0
        /// Fault scores and rep matching, summed over labelled recordings.
        public var report: EvalReport

        public var countAccuracy: Double? {
            countedRecordings == 0 ? nil : Double(exactCounts) / Double(countedRecordings)
        }

        /// Faults with no labelled example of the fault happening: their recall is unknown, so they
        /// are untested. Safety faults land here until a coach labels real reps (they're never scripted).
        public var untestedFaults: [String] {
            report.faults.filter { $0.value.recall == nil }.map { $0.key }.sorted()
        }

        /// Why this exercise fails the gate; empty when it passes. Passing needs evidence: labelled
        /// recordings, labelled examples of every fault, both targets met, scripted sets counted
        /// exactly, and every labelled rep found with no extra (phantom) reps.
        public func shortfalls(precision: Double, recall: Double) -> [String] {
            var out: [String] = []
            if labelledRecordings == 0 { out.append("no labelled recordings") }
            if !untestedFaults.isEmpty { out.append("untested faults: " + untestedFaults.joined(separator: ", ")) }
            for (id, s) in report.faults.sorted(by: { $0.key < $1.key }) {
                if let p = s.precision, p < precision { out.append("\(id) precision below target") }
                if let r = s.recall, r < recall { out.append("\(id) recall below target") }
            }
            if exactCounts < countedRecordings { out.append("rep count wrong in \(countedRecordings - exactCounts) scripted set(s)") }
            if report.matchedReps < report.labelledReps { out.append("missed labelled reps") }
            if report.detectedReps > report.labelledReps {
                out.append("extra reps detected")
            }
            return out
        }

        public func meets(precision: Double, recall: Double) -> Bool {
            shortfalls(precision: precision, recall: recall).isEmpty
        }

        public var text: String {
            var lines = ["\(exerciseID): \(recordings) recording(s), \(labelledRecordings) labelled"]
            if countedRecordings > 0 {
                lines.append("  rep count exact in \(exactCounts) of \(countedRecordings) scripted set(s)")
            }
            if report.labelledReps > 0 {
                lines.append("  reps: \(report.matchedReps) of \(report.labelledReps) labelled reps matched, \(report.detectedReps) detected")
            }
            for (id, s) in report.faults.sorted(by: { $0.key < $1.key }) {
                let p = s.precision.map { String(format: "%.2f", $0) } ?? "n/a"
                let r = s.recall.map { String(format: "%.2f", $0) } ?? "n/a"
                let untested = s.recall == nil ? "  [untested: no labelled examples]" : ""
                lines.append("  \(id): precision \(p), recall \(r) (tp \(s.truePositives), fp \(s.falsePositives), fn \(s.falseNegatives))\(untested)")
            }
            return lines.joined(separator: "\n")
        }
    }

    public var results: [ExerciseResult]
    /// Recordings that couldn't be scored, with the reason (unknown exercise, for example).
    public var skipped: [String]

    public init(results: [ExerciseResult], skipped: [String]) {
        self.results = results
        self.skipped = skipped
    }

    /// Scores every trace against its exercise's spec. `names` label skipped traces in the output.
    public static func run(_ traces: [(name: String, trace: PoseTrace)], library: ExerciseLibrary,
                           configuration: FormEngine.Configuration = .init()) -> EvalSuite {
        var byExercise: [String: ExerciseResult] = [:]
        var skipped: [String] = []
        for (name, trace) in traces {
            guard let id = trace.exerciseID ?? trace.script?.exerciseID else {
                skipped.append("\(name): no exercise id")
                continue
            }
            guard let spec = library[id] else {
                skipped.append("\(name): unknown exercise \(id)")
                continue
            }
            var result = byExercise[id] ?? ExerciseResult(
                exerciseID: id,
                report: EvalReport(exerciseID: id, labelledReps: 0, detectedReps: 0, matchedReps: 0,
                                   faults: Dictionary(uniqueKeysWithValues: spec.faults.map { ($0.id, FaultScore()) })))
            result.recordings += 1

            if spec.mode == .reps, let script = trace.script, script.expectedReps > 0 {
                let events = FormEngine.replay(trace.poseFrames, spec: spec, configuration: configuration)
                let detected = events.reduce(0) { n, e in if case .repCompleted = e { return n + 1 }; return n }
                result.countedRecordings += 1
                if detected == script.expectedReps { result.exactCounts += 1 }
            }
            if let labels = trace.labels {
                result.labelledRecordings += 1
                result.report.merge(FormEval.evaluate(trace, labels: labels, spec: spec, configuration: configuration))
            }
            byExercise[id] = result
        }
        return EvalSuite(results: byExercise.values.sorted { $0.exerciseID < $1.exerciseID }, skipped: skipped)
    }

    /// Exercises that must be scored but had no recordings.
    public func missing(_ required: [String]) -> [String] {
        let scored = Set(results.map(\.exerciseID))
        return required.filter { !scored.contains($0) }
    }

    /// The gate: something was scored, every required exercise was scored, and every scored exercise
    /// meets the targets. An empty folder never passes.
    public func failures(precision: Double, recall: Double, required: [String] = []) -> [String] {
        var out = missing(required).map { "\($0): no recordings" }
        for result in results {
            out += result.shortfalls(precision: precision, recall: recall).map { "\(result.exerciseID): \($0)" }
        }
        if results.isEmpty, out.isEmpty { out.append("no recordings were scored") }
        return out
    }

    public var text: String {
        var parts = results.map(\.text)
        if !skipped.isEmpty { parts.append("Skipped:\n" + skipped.map { "  " + $0 }.joined(separator: "\n")) }
        if parts.isEmpty { parts.append("No recordings found.") }
        return parts.joined(separator: "\n\n")
    }
}
