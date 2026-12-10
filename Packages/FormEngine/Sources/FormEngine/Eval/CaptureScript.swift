import Foundation

/// A scripted recording: the app tells the person what to do, block by block ("5 clean reps",
/// "next 3 reps: let your chest drop forward"), so every recording arrives already labelled.
///
/// Labels come from the instructions, not from the engine, so scoring the engine against them is
/// not circular. Rep counting is checked independently: the script knows how many reps were done.
///
/// Limits, stated honestly: faults done on purpose are usually bigger than real ones, so recall
/// measured on scripted data is optimistic. Borderline reps still need a coach's eye (PR 6).
public struct CaptureScript: Codable, Sendable, Equatable {
    public struct Block: Codable, Sendable, Equatable {
        /// Reps in this block (rep exercises).
        public var reps: Int?
        /// Seconds in this block (holds).
        public var seconds: Double?
        /// The fault to perform on purpose, or nil for clean form.
        public var fault: String?
        /// Spoken and shown when the block starts.
        public var instruction: String

        public init(reps: Int? = nil, seconds: Double? = nil, fault: String? = nil, instruction: String) {
            self.reps = reps
            self.seconds = seconds
            self.fault = fault
            self.instruction = instruction
        }
    }

    public var exerciseID: String
    public var blocks: [Block]

    public init(exerciseID: String, blocks: [Block]) {
        self.exerciseID = exerciseID
        self.blocks = blocks
    }

    /// Reps the person was asked for, for rep exercises.
    public var expectedReps: Int { blocks.reduce(0) { $0 + ($1.reps ?? 0) } }

    /// Seconds the hold should last, for hold exercises.
    public var expectedSeconds: Double { blocks.reduce(0) { $0 + ($1.seconds ?? 0) } }

    // MARK: - Standard scripts

    /// Clean reps, then a short block of each fault, then clean again so faults aren't confounded
    /// with fatigue at the end of the set.
    ///
    /// Critical (safety) faults are never scripted: we don't ask anyone to do the dangerous thing on
    /// purpose. Those are validated from real sets with a coach instead.
    public static func standard(for spec: ExerciseSpec, cleanReps: Int = 4, faultReps: Int = 3,
                                cleanSeconds: Double = 8, faultSeconds: Double = 6) -> CaptureScript {
        let scriptable = spec.faults.filter { $0.severity != .critical }.prefix(3)
        var blocks: [Block] = []
        switch spec.mode {
        case .reps:
            blocks.append(Block(reps: cleanReps, instruction: "First \(cleanReps) reps with your best form."))
            for fault in scriptable {
                blocks.append(Block(reps: faultReps, fault: fault.id,
                                    instruction: "Next \(faultReps) reps: \(fault.title.lowercased()), on purpose."))
            }
            if !scriptable.isEmpty {
                blocks.append(Block(reps: 2, instruction: "Last 2 reps with your best form."))
            }
        case .hold:
            blocks.append(Block(seconds: cleanSeconds, instruction: "Hold with your best form."))
            for fault in scriptable {
                blocks.append(Block(seconds: faultSeconds, fault: fault.id,
                                    instruction: "Now: \(fault.title.lowercased()), on purpose."))
                blocks.append(Block(seconds: faultSeconds, instruction: "Back to your best form."))
            }
        }
        return CaptureScript(exerciseID: spec.id, blocks: blocks)
    }

    // MARK: - Following the script live

    /// Index of the block the given 1-based rep belongs to; nil once the script is done.
    public func blockIndex(forRep rep: Int) -> Int? {
        guard rep >= 1 else { return blocks.isEmpty ? nil : 0 }
        var end = 0
        for (i, block) in blocks.enumerated() {
            end += block.reps ?? 0
            if rep <= end { return i }
        }
        return nil
    }

    /// Index of the block that covers this many seconds into the hold; nil once the script is done.
    public func blockIndex(atHoldSeconds seconds: Double) -> Int? {
        var end = 0.0
        for (i, block) in blocks.enumerated() {
            end += block.seconds ?? 0
            if seconds < end { return i }
        }
        return nil
    }

    // MARK: - Labels

    /// Labels for a rep recording. `reps` are (start, end) times in trace time, in order.
    /// Returns nil when the engine's count doesn't match the script, because then we can't tell
    /// which rep was which. The count mismatch itself is still scored by `EvalSuite`.
    public func labels(repWindows reps: [(start: Double, end: Double)]) -> TraceLabels? {
        guard reps.count == expectedReps, expectedReps > 0 else { return nil }
        let labelled = reps.enumerated().map { i, w -> TraceLabels.Rep in
            let fault = blockIndex(forRep: i + 1).flatMap { blocks[$0].fault }
            return TraceLabels.Rep(start: w.start, end: w.end, faults: fault.map { [$0] } ?? [])
        }
        return TraceLabels(reps: labelled, labeller: "script")
    }

    /// Labels for a hold recording. `holdStart` is when the hold began, in trace time.
    /// Each fault window is padded by `slack` seconds at the end: people take a moment to correct.
    public func labels(holdStart: Double, slack: Double = 1) -> TraceLabels {
        var t = holdStart
        var windows: [TraceLabels.FaultWindow] = []
        for block in blocks {
            let length = block.seconds ?? 0
            if let fault = block.fault {
                windows.append(.init(start: t, end: t + length + slack, fault: fault))
            }
            t += length
        }
        return TraceLabels(faultWindows: windows, labeller: "script")
    }
}
