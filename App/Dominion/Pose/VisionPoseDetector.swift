import CoreVideo
import FormEngine
import ImageIO
import Vision
// Scoped imports win over Vision's own `Joint` (iOS 18 SDK). `FormEngine.Joint` can't be used:
// the module also has a class named FormEngine, which shadows the module name.
import enum FormEngine.Joint
import struct FormEngine.Keypoint
import struct FormEngine.PoseFrame

/// Apple Vision 2D body pose → FormEngine `PoseFrame`.

///
/// Vision reports normalized points with the origin at the bottom left; the engine expects
/// top-left, y down, so y is flipped here. Coordinates are in the oriented (upright) image,
/// which for a portrait app is taller than wide, so the aspect ratio is height/width of the buffer.
final class VisionPoseDetector {
    private let request = VNDetectHumanBodyPoseRequest()

    private static let jointMap: [VNHumanBodyPoseObservation.JointName: Joint] = [
        .nose: .nose, .neck: .neck, .root: .root,
        .leftEye: .leftEye, .rightEye: .rightEye, .leftEar: .leftEar, .rightEar: .rightEar,
        .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
        .leftElbow: .leftElbow, .rightElbow: .rightElbow,
        .leftWrist: .leftWrist, .rightWrist: .rightWrist,
        .leftHip: .leftHip, .rightHip: .rightHip,
        .leftKnee: .leftKnee, .rightKnee: .rightKnee,
        .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
    ]

    /// Runs synchronously; call on the capture queue.
    func detect(in pixelBuffer: CVPixelBuffer, timestamp: Double, orientation: CGImagePropertyOrientation) -> PoseFrame? {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        guard let observation = request.results?.first,
              let points = try? observation.recognizedPoints(.all) else { return nil }

        var keypoints: [Joint: Keypoint] = [:]
        keypoints.reserveCapacity(points.count)
        for (name, point) in points {
            guard let joint = Self.jointMap[name], point.confidence > 0 else { continue }
            keypoints[joint] = Keypoint(x: Double(point.location.x), y: 1 - Double(point.location.y),
                                        confidence: Double(point.confidence))
        }

        let width = Double(CVPixelBufferGetWidth(pixelBuffer))
        let height = Double(CVPixelBufferGetHeight(pixelBuffer))
        let rotatedOrientations: [CGImagePropertyOrientation] = [.left, .right, .leftMirrored, .rightMirrored]
        let rotated = rotatedOrientations.contains(orientation)
        let aspect = rotated ? height / width : width / height
        return PoseFrame(timestamp: timestamp, keypoints: keypoints, aspectRatio: aspect)
    }
}
