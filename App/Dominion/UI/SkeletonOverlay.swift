import FormEngine
import SwiftUI

/// Maps engine coordinates (normalized, y down, in the upright image) onto an aspect-fill view.
struct OverlayGeometry {
    let viewSize: CGSize
    /// Image width / height.
    let aspectRatio: Double

    func point(_ k: Keypoint) -> CGPoint {
        let imageHeight = max(viewSize.width / aspectRatio, viewSize.height)
        let imageWidth = imageHeight * aspectRatio
        let x = (viewSize.width - imageWidth) / 2 + k.position.x * imageWidth
        let y = (viewSize.height - imageHeight) / 2 + k.position.y * imageHeight
        return CGPoint(x: x, y: y)
    }
}

/// Draws the tracked skeleton. Bones touching a faulty body part take the fault's colour,
/// so the person sees *where* the problem is, not just a sentence about it.
struct SkeletonOverlay: View {
    let frame: PoseFrame?
    let faulty: [Landmark: Severity]
    var minConfidence = 0.3

    private static let bones: [(Joint, Joint)] = [
        (.leftShoulder, .rightShoulder), (.leftHip, .rightHip),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.neck, .nose),
    ]

    var body: some View {
        Canvas { context, size in
            guard let frame else { return }
            let geometry = OverlayGeometry(viewSize: size, aspectRatio: frame.aspectRatio)
            func visible(_ j: Joint) -> CGPoint? {
                guard let k = frame.keypoints[j], k.confidence >= minConfidence else { return nil }
                return geometry.point(k)
            }

            for (a, b) in Self.bones {
                guard let pa = visible(a), let pb = visible(b) else { continue }
                var path = Path()
                path.move(to: pa)
                path.addLine(to: pb)
                let severity = [a, b].compactMap { faulty[$0.landmark] }.max()
                let color = severity.map(Theme.color(for:)) ?? Theme.skeleton
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: severity == nil ? 4 : 7, lineCap: .round))
            }
            for joint in Joint.allCases {
                guard let p = visible(joint) else { continue }
                let r: CGFloat = 5
                let color = faulty[joint.landmark].map(Theme.color(for:)) ?? Theme.joint
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(color))
            }
        }
        .allowsHitTesting(false)
    }
}

extension Joint {
    var landmark: Landmark {
        switch self {
        case .nose: return .nose
        case .neck: return .neck
        case .root: return .root
        case .leftEye, .rightEye: return .eye
        case .leftEar, .rightEar: return .ear
        case .leftShoulder, .rightShoulder: return .shoulder
        case .leftElbow, .rightElbow: return .elbow
        case .leftWrist, .rightWrist: return .wrist
        case .leftHip, .rightHip: return .hip
        case .leftKnee, .rightKnee: return .knee
        case .leftAnkle, .rightAnkle: return .ankle
        }
    }
}
