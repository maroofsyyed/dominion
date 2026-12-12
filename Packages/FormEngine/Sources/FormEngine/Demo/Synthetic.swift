// Debug only: shared by the tests and the app's demo mode, never shipped in a Release build.
#if DEBUG
import Foundation

/// Builds synthetic side-view skeletons so engine behaviour can be tested without recordings.
/// Coordinates are normalized, y down, person facing +x.
public enum Synthetic {
    /// Unit vector for an angle in degrees measured clockwise from straight up.
    public static func dir(_ degrees: Double) -> Vec2 {
        let r = degrees * .pi / 180
        return Vec2(sin(r), -cos(r))
    }

    public static func frame(_ t: Double, _ points: [Landmark: Vec2], confidence: Double = 0.9,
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
    public static func squat(t: Double, knee: Double, lean: Double, elbow: Double = 170,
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
    public static func pushUp(t: Double, elbow: Double, sag: Double = 0) -> PoseFrame {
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
    public static func plank(t: Double, sag: Double = 0) -> PoseFrame {
        let shoulder = Vec2(0.7, 0.7)
        let ankle = Vec2(0.15, 0.82)
        let hip = Vec2.midpoint(shoulder, ankle) + Vec2(0, sag)
        return frame(t, [.ankle: ankle, .knee: Vec2.midpoint(hip, ankle), .hip: hip, .shoulder: shoulder,
                         .elbow: Vec2(0.7, 0.82), .wrist: Vec2(0.82, 0.82), .nose: Vec2(0.78, 0.68)])
    }

    /// Reverse lunge, side view, facing +x: the left leg stays in front, the right steps back and its knee
    /// drops toward the floor. `depth` 0 standing, 1 at the bottom (front knee about 95°, back knee a little
    /// straighter, so the front knee is the one the spec measures). `lean` tilts the torso forward.
    public static func lunge(t: Double, depth p: Double, lean: Double = 5) -> PoseFrame {
        let leg = 0.22
        let hip = Vec2(0.5, 0.46 + 0.14 * p)
        let frontAnkle = Vec2(0.5 + 0.12 * p, 0.9)
        let backAnkle = Vec2(0.5 - 0.18 * p, 0.9 - 0.02 * p)
        /// Two-link leg. Front leg: the knee bends forward. Back leg: it drops toward the floor.
        func knee(_ hip: Vec2, _ ankle: Vec2, forward: Bool) -> Vec2 {
            let d = min(hypot(ankle.x - hip.x, ankle.y - hip.y), 2 * leg - 1e-6)
            let mid = Vec2((hip.x + ankle.x) / 2, (hip.y + ankle.y) / 2)
            let h = sqrt(max(0, leg * leg - d * d / 4))
            // Unit normal to hip→ankle; pick the side the knee bends to.
            var n = Vec2(-(ankle.y - hip.y) / d, (ankle.x - hip.x) / d)
            if forward ? n.x < 0 : n.y < 0 { n = Vec2(-n.x, -n.y) }
            return Vec2(mid.x + n.x * h, mid.y + n.y * h)
        }
        let shoulder = hip + dir(lean) * 0.28
        let elbow = shoulder + dir(180) * 0.13
        let wrist = elbow + dir(180) * 0.12
        var k: [Joint: Keypoint] = [:]
        func put(_ j: Joint, _ v: Vec2) { k[j] = Keypoint(position: v, confidence: 0.9) }
        put(.leftHip, hip); put(.rightHip, hip)
        put(.leftKnee, knee(hip, frontAnkle, forward: true)); put(.leftAnkle, frontAnkle)
        put(.rightKnee, knee(hip, backAnkle, forward: false)); put(.rightAnkle, backAnkle)
        for (l, r, v) in [(Joint.leftShoulder, Joint.rightShoulder, shoulder), (.leftElbow, .rightElbow, elbow),
                          (.leftWrist, .rightWrist, wrist)] { put(l, v); put(r, v) }
        put(.nose, shoulder + dir(lean) * 0.1)
        return PoseFrame(timestamp: t, keypoints: k)
    }

    /// Smooth 0 -> 1 -> 0 profile over one rep.
    public static func repProfile(_ phase: Double) -> Double {
        (1 - cos(phase * 2 * .pi)) / 2
    }

    /// Frames for `reps` repetitions at 30 fps, with a pause at the start position between reps.
    public static func repFrames(reps: Int, repSeconds: Double = 2, pause: Double = 0.5, fps: Double = 30,
                          make: (_ t: Double, _ progress: Double) -> PoseFrame) -> [PoseFrame] {
        repFrames(reps: reps, repSeconds: repSeconds, pause: pause, fps: fps) { t, p, _ in make(t, p) }
    }

    /// Same, with the 1-based rep index (0 during the opening pause) passed to `make`.
    public static func repFrames(reps: Int, repSeconds: Double = 2, pause: Double = 0.5, fps: Double = 30,
                          make: (_ t: Double, _ progress: Double, _ rep: Int) -> PoseFrame) -> [PoseFrame] {
        var frames: [PoseFrame] = []
        var t = 0.0
        let dt = 1 / fps
        func emit(_ progress: Double, _ rep: Int) {
            frames.append(make(t, progress, rep))
            t += dt
        }
        for _ in 0..<Int(pause * fps) { emit(0, 0) }
        for rep in 1...max(reps, 1) where reps > 0 {
            let n = Int(repSeconds * fps)
            for i in 0...n { emit(repProfile(Double(i) / Double(n)), rep) }
            for _ in 0..<Int(pause * fps) { emit(0, rep) }
        }
        return frames
    }

    /// Start and end time of each rep produced by `repFrames` with the default timing.
    public static func repWindows(reps: Int, repSeconds: Double = 2, pause: Double = 0.5, fps: Double = 30) -> [(Double, Double)] {
        let pauseFrames = Double(Int(pause * fps)), repFrames = Double(Int(repSeconds * fps) + 1)
        return (0..<reps).map { k in
            let start = (pauseFrames + Double(k) * (repFrames + pauseFrames)) / fps
            return (start, start + repFrames / fps)
        }
    }

    /// Glute bridge, side view, lying on the back. `lift` raises the hips (0 on the floor, about
    /// 0.13 at the top); `feetOut` moves the feet away from the hips.
    public static func gluteBridge(t: Double, lift: Double, feetOut: Double = 0) -> PoseFrame {
        let shoulder = Vec2(0.25, 0.82)
        let hip = Vec2(0.48, 0.82 - lift)
        let knee = Vec2(0.7, 0.62)
        let ankle = Vec2(0.75 + feetOut, 0.85 - feetOut * 0.4)
        return frame(t, [.ankle: ankle, .knee: knee, .hip: hip, .shoulder: shoulder,
                         .elbow: Vec2(0.36, 0.86), .wrist: Vec2(0.47, 0.87), .nose: Vec2(0.17, 0.8)])
    }

    public static func events(_ engine: FormEngine, _ frames: [PoseFrame]) -> [FormEvent] {
        frames.flatMap { engine.process($0).events }
    }

    /// Front-facing squat: `depth` 0 standing, 1 at the bottom (hips drop, knees track out).
    public static func frontSquat(t: Double, depth: Double) -> PoseFrame {
        var keypoints: [Joint: Keypoint] = [:]
        func put(_ l: Landmark, _ y: Double, halfWidth: Double) {
            keypoints[Joint.resolve(l, .left)] = Keypoint(x: 0.5 + halfWidth, y: y, confidence: 0.9)
            keypoints[Joint.resolve(l, .right)] = Keypoint(x: 0.5 - halfWidth, y: y, confidence: 0.9)
        }
        put(.shoulder, 0.3 + 0.18 * depth, halfWidth: 0.1)
        put(.elbow, 0.45 + 0.12 * depth, halfWidth: 0.12)
        put(.wrist, 0.58 + 0.05 * depth, halfWidth: 0.12)
        put(.hip, 0.58 + 0.17 * depth, halfWidth: 0.07)
        put(.knee, 0.75 + 0.02 * depth, halfWidth: 0.07 + 0.07 * depth)
        put(.ankle, 0.9, halfWidth: 0.07)
        keypoints[.nose] = Keypoint(x: 0.5, y: 0.2 + 0.18 * depth, confidence: 0.9)
        return PoseFrame(timestamp: t, keypoints: keypoints)
    }

    /// Front-facing standing pose: shoulders and hips wide apart.
    public static func frontStanding(t: Double) -> PoseFrame {
        var keypoints: [Joint: Keypoint] = [:]
        func put(_ l: Landmark, _ y: Double, halfWidth: Double) {
            keypoints[Joint.resolve(l, .left)] = Keypoint(x: 0.5 + halfWidth, y: y, confidence: 0.9)
            keypoints[Joint.resolve(l, .right)] = Keypoint(x: 0.5 - halfWidth, y: y, confidence: 0.9)
        }
        put(.shoulder, 0.3, halfWidth: 0.1)
        put(.elbow, 0.45, halfWidth: 0.12)
        put(.wrist, 0.58, halfWidth: 0.12)
        put(.hip, 0.58, halfWidth: 0.07)
        put(.knee, 0.75, halfWidth: 0.07)
        put(.ankle, 0.9, halfWidth: 0.07)
        keypoints[.nose] = Keypoint(x: 0.5, y: 0.2, confidence: 0.9)
        return PoseFrame(timestamp: t, keypoints: keypoints)
    }

}
#endif
