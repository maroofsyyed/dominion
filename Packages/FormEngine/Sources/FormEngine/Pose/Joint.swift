/// Body side. "Left" and "right" are the person's own sides, as pose models report them.
public enum Side: String, Codable, Sendable, CaseIterable {
    case left, right

    public var opposite: Side { self == .left ? .right : .left }
}

/// A body point without a side. Exercise specs are written with landmarks so one spec
/// works whichever way the person faces the camera.
public enum Landmark: String, Codable, Sendable, CaseIterable {
    case nose, eye, ear, neck, shoulder, elbow, wrist, root, hip, knee, ankle

    /// True for landmarks that exist on both sides of the body.
    public var isPaired: Bool {
        switch self {
        case .nose, .neck, .root: return false
        default: return true
        }
    }
}

/// A concrete keypoint, as delivered by a pose model. The set matches Apple Vision's
/// 2D body pose joints, which MediaPipe's 33 landmarks also cover.
public enum Joint: String, CaseIterable, Codable, Sendable {
    case nose, neck, root
    case leftEye, rightEye, leftEar, rightEar
    case leftShoulder, rightShoulder
    case leftElbow, rightElbow
    case leftWrist, rightWrist
    case leftHip, rightHip
    case leftKnee, rightKnee
    case leftAnkle, rightAnkle

    /// The joint for a landmark on a side. Unpaired landmarks ignore the side.
    public static func resolve(_ landmark: Landmark, _ side: Side) -> Joint {
        let isLeft = side == .left
        switch landmark {
        case .nose: return .nose
        case .neck: return .neck
        case .root: return .root
        case .eye: return isLeft ? .leftEye : .rightEye
        case .ear: return isLeft ? .leftEar : .rightEar
        case .shoulder: return isLeft ? .leftShoulder : .rightShoulder
        case .elbow: return isLeft ? .leftElbow : .rightElbow
        case .wrist: return isLeft ? .leftWrist : .rightWrist
        case .hip: return isLeft ? .leftHip : .rightHip
        case .knee: return isLeft ? .leftKnee : .rightKnee
        case .ankle: return isLeft ? .leftAnkle : .rightAnkle
        }
    }
}
