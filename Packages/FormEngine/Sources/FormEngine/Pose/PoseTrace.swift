import Foundation

/// A recorded sequence of pose frames, stored as JSON. Recordings let us replay real
/// sessions through the engine in tests and tune thresholds against labelled reps.
/// Only keypoints are stored, never video.
public struct PoseTrace: Codable, Sendable {
    public struct Frame: Codable, Sendable {
        /// Seconds since the trace started.
        public var t: Double
        /// Joint name to [x, y, confidence], normalized, y down.
        public var p: [String: [Double]]
    }

    public var version = 1
    public var exerciseID: String?
    public var aspectRatio: Double
    public var frames: [Frame]
    /// Human labels (rep boundaries and faults), used by `FormEval`.
    public var labels: TraceLabels?
    /// The script the person followed, when the trace was a scripted capture.
    public var script: CaptureScript?
    /// When it was recorded, for audit (ISO 8601).
    public var recordedAt: String?

    public init(exerciseID: String?, aspectRatio: Double, frames: [PoseFrame], labels: TraceLabels? = nil,
                script: CaptureScript? = nil, recordedAt: String? = nil) {
        self.exerciseID = exerciseID
        self.aspectRatio = aspectRatio
        self.labels = labels
        self.script = script
        self.recordedAt = recordedAt
        let t0 = frames.first?.timestamp ?? 0
        self.frames = frames.map { frame in
            Frame(t: frame.timestamp - t0, p: Dictionary(uniqueKeysWithValues: frame.keypoints.map { joint, k in
                (joint.rawValue, [k.position.x, k.position.y, k.confidence])
            }))
        }
    }

    public var poseFrames: [PoseFrame] {
        frames.map { f in
            var keypoints: [Joint: Keypoint] = [:]
            for (name, v) in f.p {
                guard let joint = Joint(rawValue: name), v.count == 3 else { continue }
                keypoints[joint] = Keypoint(x: v[0], y: v[1], confidence: v[2])
            }
            return PoseFrame(timestamp: f.t, keypoints: keypoints, aspectRatio: aspectRatio)
        }
    }
}
