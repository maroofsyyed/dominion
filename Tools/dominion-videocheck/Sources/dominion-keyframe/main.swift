import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision
import struct FormEngine.ExerciseLibrary
import enum FormEngine.Joint
import struct FormEngine.Keypoint
import struct FormEngine.MetricEvaluator
import struct FormEngine.PoseFrame
import struct FormEngine.Vec2
import enum FormEngine.ClipJudge

/// Route K keyframes (docs/VIDEO_PRODUCTION.md).
///   dominion-keyframe skeleton <exercise> <keyframe> <out.png>   draw the pose skeleton (9:16, graphite, white limbs, lime joints)
///   dominion-keyframe measure  <exercise> <keyframe> <still>     Vision on the still, the spec's metrics, pass/fail vs targets
/// Squat keyframes: start, peak, lean (forward-lean mistake peak).

// MARK: - Targets (docs/VIDEO_PROMPTS.md "Joint and angle targets"; correct keyframes keep margin from faults)

struct Pose { var knee: Double; var lean: Double }          // side view, facing frame-right
struct Target { var name: String; var check: ([String: Double], [Joint: Keypoint]) -> (Bool, String) }

/// Squat demos keep the arms extended forward at chest height: wrists within 10% of body height of the shoulders.
func armsTarget(_ frame: @escaping () -> PoseFrame?) -> Target {
    Target(name: "wrists near shoulder height (within 10% of body height)") { _, _ in
        guard let f = frame(), let d = ClipJudge.armDrop(f) else { return (false, "wrists not seen") }
        return (abs(d) <= ClipJudge.maxArmDrop, String(format: "wrist %.0f%% of body height %@ the shoulder", abs(d) * 100, d >= 0 ? "below" : "above"))
    }
}
var currentFrame: PoseFrame?

let squatPoses: [String: Pose] = ["start": Pose(knee: 175, lean: 5), "peak": Pose(knee: 75, lean: 35), "lean": Pose(knee: 85, lean: 65)]

func squatTargets(_ keyframe: String) -> [Target] {
    func knee(_ m: [String: Double]) -> Double? { m["knee"] }
    func lean(_ m: [String: Double]) -> Double? { m["torsoLean"] }
    func fmt(_ v: Double?) -> String { v.map { String(format: "%.0f°", $0) } ?? "not measured" }
    let arms = armsTarget { currentFrame }
    switch keyframe {
    case "start":
        return [Target(name: "knee ≥ 155° (start position)") { m, _ in ((knee(m) ?? 0) >= 155, "knee \(fmt(knee(m)))") },
                Target(name: "torso ≤ 45° (clear of forward-lean 55°)") { m, _ in ((lean(m) ?? 99) <= 45, "torso \(fmt(lean(m)))") }, arms]
    case "peak":
        return [Target(name: "knee about 75° (≤ 85°)") { m, _ in ((knee(m) ?? 180) <= 85, "knee \(fmt(knee(m)))") },
                Target(name: "torso about 35° (25–45°, clear of forward-lean 55°)") { m, _ in let v = lean(m) ?? 99; return (v >= 25 && v <= 45, "torso \(fmt(lean(m)))") },
                Target(name: "hip crease at or below the top of the knee") { _, k in
                    // y down. Vision's hip joint sits a little above the visible crease: allow 0.10 thigh-lengths.
                    guard let h = best(k, .leftHip, .rightHip), let kn = best(k, .leftKnee, .rightKnee),
                          let a = best(k, .leftAnkle, .rightAnkle) else { return (false, "hip/knee not seen") }
                    let thigh = hypot(h.x - kn.x, h.y - kn.y), _ = a
                    return (kn.y - h.y <= thigh * 0.10, String(format: "hip %.2f thigh-lengths above the knee", (kn.y - h.y) / max(thigh, 1e-6)))
                }, arms]
    case "lean":
        return [Target(name: "torso 60–65° (accept 58–70°; crosses forward-lean 55°)") { m, _ in let v = lean(m) ?? 0; return (v >= 58 && v <= 70, "torso \(fmt(lean(m)))") },
                Target(name: "knee ≤ 90°") { m, _ in ((knee(m) ?? 180) <= 90, "knee \(fmt(knee(m)))") }, arms]
    default: return []
    }
}

func best(_ k: [Joint: Keypoint], _ a: Joint, _ b: Joint) -> Vec2? {
    let ka = k[a], kb = k[b]
    let pick = (ka?.confidence ?? 0) >= (kb?.confidence ?? 0) ? ka : kb
    guard let p = pick, p.confidence >= 0.3 else { return nil }
    return p.position
}

// MARK: - Skeleton

/// Side-view squat joints in a unit frame (x right, y up), feet at the origin. Same geometry as the synthetic
/// generator: shins tilt forward, thighs close to the knee angle, torso tilts by `lean`.
func squatJoints(_ p: Pose) -> [String: CGPoint] {
    let shin = 0.24, thigh = 0.24, torso = 0.30, upper = 0.15, fore = 0.14, neck = 0.10
    // Shins tilt so the thighs end level at the bottom (a 75° knee gives about 15°): hip crease at the knee.
    let shinTilt = (180 - p.knee) * 0.143 * .pi / 180
    let ankle = CGPoint(x: 0, y: 0)
    let knee = CGPoint(x: ankle.x + shin * sin(shinTilt), y: ankle.y + shin * cos(shinTilt))
    let thighDir = shinTilt - (180 - p.knee) * .pi / 180          // rotate back by the knee's bend
    let hip = CGPoint(x: knee.x + thigh * sin(thighDir), y: knee.y + thigh * cos(thighDir))
    let l = p.lean * .pi / 180
    let shoulder = CGPoint(x: hip.x + torso * sin(l), y: hip.y + torso * cos(l))
    let elbow = CGPoint(x: shoulder.x + upper * 0.95, y: shoulder.y - upper * 0.3)   // arms forward at chest height
    let wrist = CGPoint(x: elbow.x + fore, y: elbow.y)
    let head = CGPoint(x: shoulder.x + neck * sin(l) + 0.025, y: shoulder.y + neck * cos(l) + 0.03)
    let toe = CGPoint(x: 0.10, y: 0)
    return ["ankle": ankle, "toe": toe, "knee": knee, "hip": hip, "shoulder": shoulder, "elbow": elbow, "wrist": wrist, "head": head]
}

func drawSkeleton(_ j: [String: CGPoint], to url: URL) throws {
    let W = 1080, H = 1920
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    // The hero's height: a standing figure fills about 72% of the frame; feet at the same spot in every keyframe.
    let scale = Double(H) * 0.72 / 1.02
    let origin = CGPoint(x: Double(W) * 0.34, y: Double(H) * 0.12)
    func p(_ n: String) -> CGPoint { CGPoint(x: origin.x + j[n]!.x * scale, y: origin.y + j[n]!.y * scale) }
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); ctx.setLineWidth(22); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    for (a, b) in [("toe", "ankle"), ("ankle", "knee"), ("knee", "hip"), ("hip", "shoulder"), ("shoulder", "elbow"), ("elbow", "wrist")] {
        ctx.move(to: p(a)); ctx.addLine(to: p(b)); ctx.strokePath()
    }
    let head = p("head"); ctx.setLineWidth(14)
    ctx.strokeEllipse(in: CGRect(x: head.x - 48, y: head.y - 48, width: 96, height: 96))
    ctx.setFillColor(CGColor(red: 0.78, green: 1, blue: 0.24, alpha: 1))
    for n in ["ankle", "knee", "hip", "shoulder", "elbow", "wrist"] { let c = p(n); ctx.fillEllipse(in: CGRect(x: c.x - 16, y: c.y - 16, width: 32, height: 32)) }
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); CGImageDestinationFinalize(dest)
}

// MARK: - Measure a still

let jointMap: [VNHumanBodyPoseObservation.JointName: Joint] = [
    .nose: .nose, .neck: .neck, .root: .root, .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
    .leftElbow: .leftElbow, .rightElbow: .rightElbow, .leftWrist: .leftWrist, .rightWrist: .rightWrist,
    .leftHip: .leftHip, .rightHip: .rightHip, .leftKnee: .leftKnee, .rightKnee: .rightKnee, .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
    .leftEye: .leftEye, .rightEye: .rightEye, .leftEar: .leftEar, .rightEar: .rightEar]

func measure(exercise: String, keyframe: String, path: String) throws -> Bool {
    let library = try ExerciseLibrary.bundled()
    guard let spec = library[exercise] else { print("unknown exercise"); return false }
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("can't read \(path)"); return false }
    let request = VNDetectHumanBodyPoseRequest()
    try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    guard let obs = request.results?.first, let pts = try? obs.recognizedPoints(.all) else {
        print("FAIL \(path): no body found"); return false
    }
    var k: [Joint: Keypoint] = [:]
    for (n, p) in pts where p.confidence > 0 { if let j = jointMap[n] { k[j] = Keypoint(x: Double(p.location.x), y: 1 - Double(p.location.y), confidence: Double(p.confidence)) } }
    let frame = PoseFrame(timestamp: 0, keypoints: k, aspectRatio: Double(image.width) / Double(image.height))
    currentFrame = frame
    let metrics = MetricEvaluator(minConfidence: spec.minConfidence ?? 0.3).evaluate(spec.metrics, in: frame)
    var ok = true
    var lines: [String] = []
    for t in squatTargets(keyframe) {
        let (pass, value) = t.check(metrics, k)
        ok = ok && pass
        lines.append("  \(pass ? "✓" : "✗") \(t.name): \(value)")
    }
    print("\(ok ? "PASS" : "FAIL") \(URL(fileURLWithPath: path).lastPathComponent) [\(keyframe)] " +
          metrics.sorted { $0.key < $1.key }.map { "\($0.key) \(String(format: "%.0f", $0.value))" }.joined(separator: ", "))
    lines.forEach { print($0) }
    return ok
}

let args = Array(CommandLine.arguments.dropFirst())
switch (args.first, args.count) {
case ("skeleton", 4) where args[1] == "squat":
    guard let pose = squatPoses[args[2]] else { print("keyframes: start, peak, lean"); exit(2) }
    try drawSkeleton(squatJoints(pose), to: URL(fileURLWithPath: args[3]))
    print("drew \(args[3])")
case ("measure", 4):
    exit(try measure(exercise: args[1], keyframe: args[2], path: args[3]) ? 0 : 1)
default:
    print("usage: dominion-keyframe skeleton squat <start|peak|lean> <out.png> | measure <exercise> <keyframe> <still>")
    exit(2)
}
