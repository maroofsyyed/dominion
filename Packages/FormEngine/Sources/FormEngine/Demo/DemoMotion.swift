// Debug only: drives the app's demo mode (Simulator screenshots, UI tests). Never in a Release build.
#if DEBUG
import Foundation

/// Which motion the demo plays.
public enum DemoScript: String, CaseIterable, Sendable {
    /// Clean reps, or a steady hold.
    case clean
    /// Reps (or a hold) that break the spec's main fault.
    case faults
    /// Two clean reps, then nobody in frame for five seconds, on a loop.
    case lost
    /// A hold that starts clean and sags after a few seconds. Rep exercises play `clean`.
    case hold
}

/// A synthetic person doing an exercise, as a function of time, so the demo can drive the real
/// `FormEngine` and the real UI without a camera. Geometry comes from `Synthetic` (the same frames the
/// tests use), fitted into a portrait camera frame so angles survive the aspect correction.
public struct DemoMotion: Sendable {
    public enum Framing: Sendable {
        case full
        /// Feet out of view: the setup check stays on "step back" for a screenshot.
        case feetHidden
    }

    /// The five exercises on the validation path have their own geometry; other rep exercises borrow
    /// the squat and other holds borrow the plank, which is enough to show the UI.
    public static let exercisesWithGeometry = ["squat", "push-up", "lunge", "plank", "glute-bridge"]

    /// 720 × 1280 portrait, like the camera.
    public static let portraitAspect = 720.0 / 1280.0
    /// Seconds standing still before the first rep, so the set starts like a real one.
    public static let leadIn = 1.5
    /// Seconds per rep. Demo mode can slow it (`-demoRepSeconds`) so a UI test has time to look between reps.
    nonisolated(unsafe) public static var repSeconds = 2.0
    static let pause = 0.8
    static let lostAfterReps = 2
    static let lostSeconds = 5.0

    public let exerciseID: String
    public let mode: ExerciseMode
    /// Front-view exercises get a figure facing the camera, so the setup check sees the right view.
    public let facesCamera: Bool
    public let script: DemoScript
    public let aspectRatio: Double
    public var framing: Framing

    public init(spec: ExerciseSpec, script: DemoScript, framing: Framing = .full,
                aspectRatio: Double = DemoMotion.portraitAspect) {
        self.exerciseID = spec.id
        self.mode = spec.mode
        self.facesCamera = spec.cameraView == .front
        self.script = script
        self.framing = framing
        self.aspectRatio = aspectRatio
    }

    /// Seconds per rep cycle (movement plus the pause after it).
    public static var cycle: Double { repSeconds + pause }

    /// The pose `t` seconds after the motion started, stamped with `timestamp`.
    public func frame(at t: Double, timestamp: Double) -> PoseFrame {
        var raw: PoseFrame
        switch mode {
        case .reps: raw = repFrame(at: t)
        case .hold: raw = holdFrame(at: t)
        }
        if script == .lost, isLost(at: t) {
            return PoseFrame(timestamp: timestamp, keypoints: [:], aspectRatio: aspectRatio)
        }
        raw = fitted(raw)
        if framing == .feetHidden {
            raw.keypoints[.leftAnkle] = nil
            raw.keypoints[.rightAnkle] = nil
        }
        return PoseFrame(timestamp: timestamp, keypoints: raw.keypoints, aspectRatio: aspectRatio)
    }

    // MARK: - Reps

    /// 0 at rest, 1 at the bottom of the rep, plus the 1-based rep index (0 in the lead-in).
    func repProgress(at t: Double) -> (progress: Double, rep: Int) {
        var local = t - Self.leadIn
        if script == .lost {
            let loop = Double(Self.lostAfterReps) * Self.cycle + Self.lostSeconds
            local = local.truncatingRemainder(dividingBy: loop)
        }
        guard local > 0 else { return (0, 0) }
        let rep = Int(local / Self.cycle) + 1
        let within = local - Double(rep - 1) * Self.cycle
        guard within < Self.repSeconds else { return (0, rep) }
        return (Synthetic.repProfile(within / Self.repSeconds), rep)
    }

    func isLost(at t: Double) -> Bool {
        let local = t - Self.leadIn
        guard local > 0 else { return false }
        let loop = Double(Self.lostAfterReps) * Self.cycle + Self.lostSeconds
        return local.truncatingRemainder(dividingBy: loop) >= Double(Self.lostAfterReps) * Self.cycle
    }

    private func repFrame(at t: Double) -> PoseFrame {
        let p = repProgress(at: t).progress
        let fault = script == .faults
        if facesCamera { return Synthetic.frontSquat(t: t, depth: p) }
        switch exerciseID {
        case "push-up":
            return Synthetic.pushUp(t: t, elbow: 165 - 75 * p, sag: fault ? 0.09 * p : 0)
        case "glute-bridge":
            return Synthetic.gluteBridge(t: t, lift: 0.13 * p, feetOut: fault ? 0.2 : 0)
        case "lunge":
            return Synthetic.lunge(t: t, depth: p, lean: 5 + (fault ? 35 : 5) * p)
        default:
            return Synthetic.squat(t: t, knee: 175 - 85 * p, lean: 5 + (fault ? 60 : 25) * p)
        }
    }

    // MARK: - Holds

    private func holdFrame(at t: Double) -> PoseFrame {
        if facesCamera { return Synthetic.frontStanding(t: t) }
        let sag: Double
        switch script {
        case .clean, .lost: sag = 0
        case .faults: sag = t > Self.leadIn ? 0.08 : 0
        case .hold: sag = min(0.08, max(0, t - 6) * 0.02)
        }
        return Synthetic.plank(t: t, sag: sag)
    }

    // MARK: - Fitting

    /// Shrinks the side-view figure about its centre and stretches x by 1 / aspect, so the engine's
    /// aspect correction (x × aspect) gives back the original proportions: same angles, in frame.
    func fitted(_ frame: PoseFrame) -> PoseFrame {
        // Lying-down moves are wide: shrink them more so they fit the narrow portrait frame.
        let scale = exerciseID == "glute-bridge" ? 0.55 : 0.7
        let centre = Vec2(0.5, 0.55)
        var out = frame
        for (joint, k) in frame.keypoints {
            let x = centre.x + (k.position.x - centre.x) * scale / aspectRatio
            let y = centre.y + (k.position.y - centre.y) * scale
            out.keypoints[joint] = Keypoint(x: x, y: y, confidence: k.confidence)
        }
        return out
    }
}
#endif
