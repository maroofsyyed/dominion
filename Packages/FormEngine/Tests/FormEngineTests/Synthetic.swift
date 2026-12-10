import Foundation
@testable import FormEngine

/// Builds synthetic side-view skeletons so engine behaviour can be tested without recordings.
/// Coordinates are normalized, y down, person facing +x.
enum Synthetic {
    /// Unit vector for an angle in degrees measured clockwise from straight up.
    static func dir(_ degrees: Double) -> Vec2 {
        let r = degrees * .pi / 180
        return Vec2(sin(r), -cos(r))
    }

    static func frame(_ t: Double, _ points: [Landmark: Vec2], confidence: Double = 0.9,
                      extra: [Joint: Keypoint] = [:]) -> PoseFrame {
        var keypoints: [Joint: Keypoint] = [:]
        for (landmark, p) in points {
            if landmark.isPaired {
                keypoints[Joint.resolve(landmark, .left)] = Keypoint(position: p, confidence: confidence)
                keypoints[Joint.resolve(landmark, .right)] = Keypoint(position: p, confidence: confidence * 0.9)
            } else {
                keypoints[Joint.resolve(landmark, .left)] = Keypoint(position: p, confidence: confidence)
            }
        }
        for (j, k) in extra { keypoints[j] = k }
        return PoseFrame(timestamp: t, keypoints: keypoints)
    }

    /// Standing or squatting, side view. `knee` is the interior knee angle; `lean` is the torso's
    /// forward tilt from vertical; `elbow` is the interior elbow angle of hanging arms.
    static func squat(t: Double, knee: Double, lean: Double, elbow: Double = 170,
                      confidence: Double = 0.9) -> PoseFrame {
        let a = (180 - knee) / 2
        let ankle = Vec2(0.5, 0.9)
        let kneeP = ankle + dir(a) * 0.22
        let hip = kneeP + dir(-a) * 0.22
        let shoulder = hip + dir(lean) * 0.28
        let elbowP = shoulder + dir(180) * 0.13
        let wrist = elbowP + dir(180 - (180 - elbow)) * 0.12
        let nose = shoulder + dir(lean) * 0.1
        return frame(t, [.ankle: ankle, .knee: kneeP, .hip: hip, .shoulder: shoulder,
                         .elbow: elbowP, .wrist: wrist, .nose: nose], confidence: confidence)
    }

    /// High plank / push-up, side view. `sag` moves the hip down (positive) or up (negative).
    static func pushUp(t: Double, elbow: Double, sag: Double = 0) -> PoseFrame {
        let b = (180 - elbow) / 2
        let wrist = Vec2(0.75, 0.85)
        let elbowP = wrist + dir(-b) * 0.12
        let shoulder = elbowP + dir(b) * 0.13
        let ankle = Vec2(0.15, 0.85)
        let knee = Vec2.midpoint(ankle, Vec2.midpoint(shoulder, ankle))
        let hip = Vec2.midpoint(shoulder, ankle) + Vec2(0, sag)
        let nose = shoulder + Vec2(0.08, 0)
        return frame(t, [.ankle: ankle, .knee: knee, .hip: hip, .shoulder: shoulder,
                         .elbow: elbowP, .wrist: wrist, .nose: nose])
    }

    /// Forearm plank, side view.
    static func plank(t: Double, sag: Double = 0) -> PoseFrame {
        let shoulder = Vec2(0.7, 0.7)
        let ankle = Vec2(0.15, 0.82)
        let hip = Vec2.midpoint(shoulder, ankle) + Vec2(0, sag)
        return frame(t, [.ankle: ankle, .knee: Vec2.midpoint(hip, ankle), .hip: hip, .shoulder: shoulder,
                         .elbow: Vec2(0.7, 0.82), .wrist: Vec2(0.82, 0.82), .nose: Vec2(0.78, 0.68)])
    }

    /// Smooth 0 -> 1 -> 0 profile over one rep.
    static func repProfile(_ phase: Double) -> Double {
        (1 - cos(phase * 2 * .pi)) / 2
    }

    /// Frames for `reps` repetitions at 30 fps, with a pause at the start position between reps.
    static func repFrames(reps: Int, repSeconds: Double = 2, pause: Double = 0.5, fps: Double = 30,
                          make: (_ t: Double, _ progress: Double) -> PoseFrame) -> [PoseFrame] {
        var frames: [PoseFrame] = []
        var t = 0.0
        let dt = 1 / fps
        func emit(_ progress: Double) {
            frames.append(make(t, progress))
            t += dt
        }
        for _ in 0..<Int(pause * fps) { emit(0) }
        for _ in 0..<reps {
            let n = Int(repSeconds * fps)
            for i in 0...n { emit(repProfile(Double(i) / Double(n))) }
            for _ in 0..<Int(pause * fps) { emit(0) }
        }
        return frames
    }

    static func events(_ engine: FormEngine, _ frames: [PoseFrame]) -> [FormEvent] {
        frames.flatMap { engine.process($0).events }
    }
}

extension Array where Element == FormEvent {
    var completedReps: [RepSummary] {
        compactMap { if case let .repCompleted(r) = $0 { return r } else { return nil } }
    }
    var partialReps: [PartialRep] {
        compactMap { if case let .partialRep(p) = $0 { return p } else { return nil } }
    }
    var faults: [FaultEvent] {
        compactMap { if case let .fault(f) = $0 { return f } else { return nil } }
    }
}

enum Fixtures {
    static let library: ExerciseLibrary = {
        do { return try ExerciseLibrary.bundled() } catch { fatalError("Bundled library failed to load: \(error)") }
    }()

    static func spec(_ id: String) -> ExerciseSpec {
        guard let spec = library[id] else { fatalError("Missing spec \(id)") }
        return spec
    }

    static var noSmoothing: FormEngine.Configuration {
        var c = FormEngine.Configuration()
        c.smoothing = false
        return c
    }
}
