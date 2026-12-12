import Foundation

/// The QA gate for form-preview clips (docs/VIDEO_PRODUCTION.md, "QA gate"): an AI-generated clip ships
/// only if our own form engine agrees with it. Pure logic on a keypoint trace plus the file's technical
/// facts, so it's tested everywhere; `Tools/dominion-videocheck` supplies the trace (Apple Vision) and facts.
public enum ClipJudge {
    /// What the clip is supposed to show.
    public enum Expectation: Sendable, Equatable {
        case correct
        case mistake(faultID: String)

        /// "correct" or "fault:forward-lean".
        public init?(_ text: String) {
            if text == "correct" { self = .correct; return }
            guard text.hasPrefix("fault:") else { return nil }
            let id = String(text.dropFirst(6))
            guard !id.isEmpty else { return nil }
            self = .mistake(faultID: id)
        }
    }

    /// Facts about the file, measured by the tool.
    public struct Technical: Sendable, Equatable {
        public var duration: Double
        public var width: Int
        public var height: Int
        public var bytes: Int
        /// Drafts (360p) skip the size limit; the 720p final must meet it.
        public var isDraft: Bool

        public init(duration: Double, width: Int, height: Int, bytes: Int, isDraft: Bool = false) {
            self.duration = duration
            self.width = width
            self.height = height
            self.bytes = bytes
            self.isDraft = isDraft
        }
    }

    public struct Verdict: Sendable, Equatable {
        public var passed: Bool { failures.isEmpty }
        /// Why it failed, one line each, in plain words.
        public var failures: [String]
        /// What was measured, for the report.
        public var notes: [String]
    }

    public static let durationRange = 4.0...5.0
    public static let aspect = 9.0 / 16.0
    public static let maxBytes = 500_000
    /// Longest run of frames allowed with a needed joint missing.
    public static let maxMissingRun = 3
    /// Largest mean joint distance (normalized, aspect-corrected) between the first and last pose.
    public static let maxSeam = 0.06
    public static let minHold = 3.0
    /// Exercises whose demo keeps the arms extended forward at chest height the whole rep (FORM_REFERENCE
    /// start pose). Their clips fail if a wrist drops more than `maxArmDrop` body heights below the shoulder.
    public static let armsForward: Set<String> = ["squat"]
    public static let maxArmDrop = 0.10

    /// `checkArms` defaults to on for `armsForward` exercises; only synthetic fixtures (whose figure lets the
    /// arms hang) turn it off.
    public static func judge(_ trace: PoseTrace, spec: ExerciseSpec, expect: Expectation,
                             technical: Technical, checkArms: Bool? = nil) -> Verdict {
        var failures: [String] = []
        var notes: [String] = []
        let frames = trace.poseFrames

        // 1. Technical spec.
        if !durationRange.contains(technical.duration) {
            failures.append(String(format: "Duration %.2f s (needs 4–5 s)", technical.duration))
        }
        let ratio = technical.height > 0 ? Double(technical.width) / Double(technical.height) : 0
        if abs(ratio - aspect) > 0.01 { failures.append("Aspect \(technical.width)×\(technical.height) (needs 9:16)") }
        if !technical.isDraft, technical.bytes > maxBytes {
            failures.append("File \(technical.bytes / 1000) KB (needs ≤ \(maxBytes / 1000) KB)")
        }
        guard !frames.isEmpty else {
            failures.append("No body found in any frame")
            return Verdict(failures: failures, notes: notes)
        }

        // 2. Whole body in frame: the joints the spec measures, on the better-seen side.
        let minConfidence = spec.minConfidence ?? 0.3
        let needed = Set(spec.metrics.values.flatMap(\.points))
        var run = 0, worstRun = 0
        for f in frames {
            let ok = needed.allSatisfy { l in
                let a = f.keypoints[Joint.resolve(l, .left)]?.confidence ?? 0
                let b = l.isPaired ? (f.keypoints[Joint.resolve(l, .right)]?.confidence ?? 0) : a
                return max(a, b) >= minConfidence
            }
            run = ok ? 0 : run + 1
            worstRun = max(worstRun, run)
        }
        if worstRun > maxMissingRun { failures.append("Body not fully visible for \(worstRun) frames in a row (max \(maxMissingRun))") }

        // 3. Seamless loop: first and last pose close together.
        if let seam = seamDistance(frames.first!, frames.last!) {
            notes.append(String(format: "Loop seam %.3f", seam))
            if seam > maxSeam { failures.append(String(format: "Loop seam %.3f (max %.2f): first and last pose differ", seam, maxSeam)) }
        } else {
            failures.append("Loop seam can't be measured: first or last frame has no body")
        }

        // 3b. Arms stay forward at chest height (squat demos): no wrist drop in any frame.
        if checkArms ?? armsForward.contains(spec.id) {
            let drops = frames.compactMap(armDrop)
            if let worst = drops.max() {
                notes.append(String(format: "Arm drop max %.2f body heights", worst))
                if worst > maxArmDrop {
                    failures.append(String(format: "Arms drop %.0f%% of body height below the shoulders (max %.0f%%)", worst * 100, maxArmDrop * 100))
                }
            } else {
                failures.append("Arms can't be measured: wrists or shoulders not seen")
            }
        }

        // 4. Setup check passes for the spec's camera view.
        var monitor = SetupMonitor(spec: spec)
        monitor.holdFor = 0.5
        var setupPassed = false
        for f in frames where monitor.update(f, at: f.timestamp).isStable { setupPassed = true; break }
        if !setupPassed { failures.append("Setup check never passed for a \(spec.cameraView.rawValue) view") }

        // 5. The engine's judgement.
        let events = FormEngine.replay(frames, spec: spec)
        let faults = Set(events.compactMap { e -> String? in if case let .fault(f) = e { return f.faultID }; return nil })
        let reps = events.filter { if case .repCompleted = $0 { return true }; return false }.count
        let partials = events.filter { if case .partialRep = $0 { return true }; return false }.count
        var held = 0.0
        for e in events { if case let .holdEnded(s) = e { held = max(held, s) } }
        if spec.mode == .hold {
            // A clip may end mid-hold: measure the hold from the frames too.
            let engine = FormEngine(spec: spec)
            for f in frames { held = max(held, engine.process(f).holdSeconds) }
        }
        notes.append("Reps \(reps), partial \(partials), hold \(String(format: "%.1f", held)) s, faults: \(faults.isEmpty ? "none" : faults.sorted().joined(separator: ", "))")

        switch expect {
        case .correct:
            if !faults.isEmpty { failures.append("Faults fired on a correct clip: \(faults.sorted().joined(separator: ", "))") }
            switch spec.mode {
            case .reps:
                if reps != 1 { failures.append("Expected exactly one full rep, counted \(reps)") }
                if partials > 0 { failures.append("Partial rep detected") }
            case .hold:
                if held < minHold { failures.append(String(format: "Held %.1f s (needs ≥ %.0f s)", held, minHold)) }
            }
        case let .mistake(id):
            if !spec.faults.contains(where: { $0.id == id }) { failures.append("Spec \(spec.id) has no fault \(id)") }
            if !faults.contains(id) { failures.append("The named fault \(id) never fired") }
            let others = faults.subtracting([id])
            if !others.isEmpty { failures.append("Other faults fired too: \(others.sorted().joined(separator: ", "))") }
        }
        return Verdict(failures: failures, notes: notes)
    }

    /// How far the wrist sits below the shoulder, in body heights (positive = below), on the better-seen side.
    /// Body height is shin + thigh + torso + shoulder-to-nose, so it doesn't change when the athlete crouches.
    public static func armDrop(_ f: PoseFrame) -> Double? {
        let r = f.aspectRatio
        func pt(_ j: Joint) -> Vec2? {
            guard let k = f.keypoints[j], k.confidence >= 0.3 else { return nil }
            return k.position
        }
        func len(_ a: Vec2, _ b: Vec2) -> Double { hypot((a.x - b.x) * r, a.y - b.y) }
        var best: (conf: Double, drop: Double)?
        for side in [Side.left, .right] {
            let names: [Landmark] = [.wrist, .shoulder, .hip, .knee, .ankle]
            let joints = names.map { Joint.resolve($0, side) }
            guard let w = pt(joints[0]), let sh = pt(joints[1]), let h = pt(joints[2]), let k = pt(joints[3]),
                  let a = pt(joints[4]), let nose = pt(.nose) else { continue }
            let height = len(a, k) + len(k, h) + len(h, sh) + len(sh, nose)
            guard height > 0.05 else { continue }
            let conf = joints.compactMap { f.keypoints[$0]?.confidence }.min() ?? 0
            if best == nil || conf > best!.conf { best = (conf, (w.y - sh.y) / height) }
        }
        return best?.drop
    }

    /// Mean distance between matching joints of two poses (x scaled by aspect), or nil with too few shared joints.
    static func seamDistance(_ a: PoseFrame, _ b: PoseFrame) -> Double? {
        let shared = Set(a.keypoints.keys).intersection(b.keypoints.keys).filter {
            (a.keypoints[$0]?.confidence ?? 0) >= 0.3 && (b.keypoints[$0]?.confidence ?? 0) >= 0.3
        }
        guard shared.count >= 6 else { return nil }
        let r = a.aspectRatio
        let total = shared.reduce(0.0) { sum, j in
            let p = a.keypoints[j]!.position, q = b.keypoints[j]!.position
            return sum + hypot((p.x - q.x) * r, p.y - q.y)
        }
        return total / Double(shared.count)
    }
}
