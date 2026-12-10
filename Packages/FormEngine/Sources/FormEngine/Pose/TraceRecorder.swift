import Foundation

/// Collects pose frames during a set so they can be saved as a `PoseTrace`.
///
/// Cost per frame is one array append of a value type (microseconds), so it is safe on the
/// pipeline queue inside the 2 ms engine budget. Capped so a forgotten recording can't grow
/// without bound: 10 minutes at 30 fps is about 18,000 frames, roughly 6 MB of JSON.
public struct TraceRecorder: Sendable {
    public private(set) var frames: [PoseFrame] = []
    public let maxFrames: Int
    /// True once the cap was hit and later frames were dropped.
    public private(set) var truncated = false

    public init(maxFrames: Int = 18_000) {
        self.maxFrames = maxFrames
        frames.reserveCapacity(min(maxFrames, 1_800))
    }

    /// Timestamp of the first frame: trace time zero.
    public var origin: Double? { frames.first?.timestamp }

    public mutating func append(_ frame: PoseFrame) {
        guard frames.count < maxFrames else {
            truncated = true
            return
        }
        frames.append(frame)
    }

    /// The aspect ratio of the recording: the first frame that has one.
    public var aspectRatio: Double { frames.first(where: { !$0.keypoints.isEmpty })?.aspectRatio ?? frames.first?.aspectRatio ?? 1 }
}
