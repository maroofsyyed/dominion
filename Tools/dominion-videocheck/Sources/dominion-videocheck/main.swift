import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision
// `FormEngine` is also a class name inside the module; import the pieces explicitly.
import enum FormEngine.ClipJudge
import struct FormEngine.ExerciseLibrary
import enum FormEngine.Joint
import struct FormEngine.Keypoint
import struct FormEngine.PoseFrame
import struct FormEngine.PoseTrace

/// dominion-videocheck <clip.mp4> --exercise squat --expect correct|fault:<id> [--draft]
///                     [--trace-in trace.json] [--report clips/REPORT.md] [--sheet out.png]
///
/// Runs Apple Vision body pose on every frame (or reads --trace-in), writes the keypoint trace next to the
/// clip (<clip>.trace.json, used by the app to draw the overlay), judges it with FormEngine's ClipJudge,
/// writes a 6-frame contact sheet, and appends a line to the report. Exit 0 = pass, 1 = fail, 2 = usage.

struct Options {
    var clip = ""
    var exercise = ""
    var expect = ""
    var draft = false
    var traceIn: String?
    var report: String?
    var sheet: String?
}

func parse() -> Options? {
    var o = Options()
    var args = Array(CommandLine.arguments.dropFirst())
    while !args.isEmpty {
        let a = args.removeFirst()
        switch a {
        case "--exercise": o.exercise = args.isEmpty ? "" : args.removeFirst()
        case "--expect": o.expect = args.isEmpty ? "" : args.removeFirst()
        case "--draft": o.draft = true
        case "--trace-in": o.traceIn = args.isEmpty ? nil : args.removeFirst()
        case "--report": o.report = args.isEmpty ? nil : args.removeFirst()
        case "--sheet": o.sheet = args.isEmpty ? nil : args.removeFirst()
        default: o.clip = a
        }
    }
    return o.clip.isEmpty || o.exercise.isEmpty || o.expect.isEmpty ? nil : o
}

let jointMap: [VNHumanBodyPoseObservation.JointName: Joint] = [
    .nose: .nose, .neck: .neck, .root: .root,
    .leftEye: .leftEye, .rightEye: .rightEye, .leftEar: .leftEar, .rightEar: .rightEar,
    .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder, .leftElbow: .leftElbow, .rightElbow: .rightElbow,
    .leftWrist: .leftWrist, .rightWrist: .rightWrist, .leftHip: .leftHip, .rightHip: .rightHip,
    .leftKnee: .leftKnee, .rightKnee: .rightKnee, .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
]

/// Vision pose on every frame. Same mapping as the app (y flipped to top-left, y down).
func extractTrace(_ url: URL, exercise: String) async throws -> (PoseTrace, ClipJudge.Technical) {
    let asset = AVURLAsset(url: url)
    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
        throw NSError(domain: "videocheck", code: 1, userInfo: [NSLocalizedDescriptionKey: "No video track"])
    }
    let natural = try await track.load(.naturalSize)
    let transform = try await track.load(.preferredTransform)
    let oriented = natural.applying(transform)
    let width = Int(abs(oriented.width.rounded())), height = Int(abs(oriented.height.rounded()))
    let duration = try await asset.load(.duration).seconds
    let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0

    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    reader.add(output)
    reader.startReading()
    let aspect = Double(width) / Double(max(height, 1))
    var frames: [PoseFrame] = []
    let request = VNDetectHumanBodyPoseRequest()
    while let sample = output.copyNextSampleBuffer() {
        let t = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up, options: [:])
        try? handler.perform([request])
        var keypoints: [Joint: Keypoint] = [:]
        let best = (request.results ?? []).max { a, b in
            ((try? a.recognizedPoints(.all).values.filter { $0.confidence >= 0.3 }.count) ?? 0)
                < ((try? b.recognizedPoints(.all).values.filter { $0.confidence >= 0.3 }.count) ?? 0)
        }
        if let points = try? best?.recognizedPoints(.all) {
            for (name, p) in points where p.confidence > 0 {
                if let j = jointMap[name] { keypoints[j] = Keypoint(x: Double(p.location.x), y: 1 - Double(p.location.y), confidence: Double(p.confidence)) }
            }
        }
        // Frames with no body are kept (empty), so "not fully visible" is counted honestly.
        frames.append(PoseFrame(timestamp: t, keypoints: keypoints, aspectRatio: aspect))
    }
    let bodyFrames = frames.contains { !$0.keypoints.isEmpty } ? frames : []
    let trace = PoseTrace(exerciseID: exercise, aspectRatio: aspect, frames: bodyFrames, recordedAt: ISO8601DateFormatter().string(from: Date()))
    return (trace, ClipJudge.Technical(duration: duration, width: width, height: height, bytes: bytes))
}

/// Six evenly spaced frames side by side, for a human glance.
func writeContactSheet(_ url: URL, to out: URL) async {
    let asset = AVURLAsset(url: url)
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 240, height: 426)
    guard let duration = try? await asset.load(.duration).seconds, duration > 0 else { return }
    var images: [CGImage] = []
    for i in 0..<6 {
        let t = CMTime(seconds: duration * (Double(i) + 0.5) / 6, preferredTimescale: 600)
        if let (img, _) = try? await generator.image(at: t) { images.append(img) }
    }
    guard let first = images.first else { return }
    let w = first.width, h = first.height
    guard let ctx = CGContext(data: nil, width: w * images.count, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
    for (i, img) in images.enumerated() { ctx.draw(img, in: CGRect(x: i * w, y: 0, width: w, height: h)) }
    guard let sheet = ctx.makeImage(), let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, sheet, nil)
    CGImageDestinationFinalize(dest)
}

func run() async -> Int32 {
    guard let o = parse(), let expect = ClipJudge.Expectation(o.expect) else {
        FileHandle.standardError.write(Data("usage: dominion-videocheck <clip> --exercise <id> --expect correct|fault:<id> [--draft] [--trace-in t.json] [--report REPORT.md] [--sheet out.png]\n".utf8))
        return 2
    }
    do {
        let library = try ExerciseLibrary.bundled()
        guard let spec = library[o.exercise] else {
            FileHandle.standardError.write(Data("unknown exercise \(o.exercise)\n".utf8)); return 2
        }
        let url = URL(fileURLWithPath: o.clip)
        var (trace, technical) = try await extractTrace(url, exercise: spec.id)
        if let traceIn = o.traceIn {
            // Judge a known trace against this file's technical facts (tests, and re-checks without Vision).
            trace = try JSONDecoder().decode(PoseTrace.self, from: Data(contentsOf: URL(fileURLWithPath: traceIn)))
        } else {
            let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
            try enc.encode(trace).write(to: url.deletingPathExtension().appendingPathExtension("trace.json"))
        }
        technical.isDraft = o.draft
        let verdict = ClipJudge.judge(trace, spec: spec, expect: expect, technical: technical)
        let sheet = URL(fileURLWithPath: o.sheet ?? url.deletingPathExtension().appendingPathExtension("sheet.png").path)
        await writeContactSheet(url, to: sheet)

        let status = verdict.passed ? "PASS" : "FAIL"
        let line = "| \(url.lastPathComponent) | \(spec.id) | \(o.expect) | **\(status)** | \((verdict.failures.isEmpty ? verdict.notes : verdict.failures).joined(separator: "; ")) | ![](\(sheet.lastPathComponent)) |"
        print("\(status) \(url.lastPathComponent)")
        for f in verdict.failures { print("  ✗ \(f)") }
        for n in verdict.notes { print("  · \(n)") }
        if let report = o.report {
            let reportURL = URL(fileURLWithPath: report)
            if !FileManager.default.fileExists(atPath: report) {
                try "# Clip QA report\n\nGenerated by `Tools/dominion-videocheck`. A clip ships only if it passes.\n\n| Clip | Exercise | Expect | Result | Why | Sheet |\n|---|---|---|---|---|---|\n"
                    .write(to: reportURL, atomically: true, encoding: .utf8)
            }
            let h = try FileHandle(forWritingTo: reportURL)
            h.seekToEndOfFile(); h.write(Data((line + "\n").utf8)); try h.close()
        }
        return verdict.passed ? 0 : 1
    } catch {
        FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
        return 1
    }
}

let code = await run()
exit(code)
