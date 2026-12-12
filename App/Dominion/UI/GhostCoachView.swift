import FormEngine
import SwiftUI

/// The ghost coach: a clean reference rep drawn as a stylised figure, with the joints the exercise
/// is judged on glowing. It plays from a keypoint trace (`GhostReference`), so it costs a Canvas
/// redraw per display frame only while it's on screen, and nothing in the camera or engine path.
/// Reduce Motion shows three stills (start, bottom, finish) instead of the loop.
struct GhostCoachView: View {
    let reference: GhostReference
    let spec: ExerciseSpec
    /// Plays once and calls `onFinish`, or loops when nil.
    var onFinish: (() -> Void)? = nil
    /// Stills instead of the loop even without Reduce Motion (a static demo screenshot).
    var stillsOnly = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        Group {
            if reduceMotion || stillsOnly {
                stills
            } else {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSince(start)
                    GhostFigure(frame: reference.frame(at: t), highlighted: GhostReference.keyLandmarks(for: spec),
                                bounds: bounds)
                        .onChange(of: t >= reference.duration) { _, done in
                            if done, let onFinish { onFinish() }
                        }
                }
            }
        }
        .onAppear { start = Date() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ghost coach showing one clean \(spec.name.lowercased())")
        .accessibilityIdentifier("ghostCoach")
    }

    /// The whole rep's extent in image space (x scaled by aspect), so the figure fills its space and
    /// keeps one scale through the loop.
    private var bounds: CGRect {
        let a = reference.aspectRatio
        let pts = reference.frames.flatMap { $0.keypoints.values.map { CGPoint(x: $0.position.x * a, y: $0.position.y) } }
        guard let minX = pts.map(\.x).min(), let maxX = pts.map(\.x).max(),
              let minY = pts.map(\.y).min(), let maxY = pts.map(\.y).max() else { return CGRect(x: 0, y: 0, width: a, height: 1) }
        return CGRect(x: minX, y: minY, width: max(maxX - minX, 0.01), height: max(maxY - minY, 0.01))
    }

    private var stills: some View {
        HStack(spacing: 0) {
            ForEach(Array(reference.keyFrames(spec: spec).enumerated()), id: \.offset) { _, frame in
                GhostFigure(frame: frame, highlighted: GhostReference.keyLandmarks(for: spec), bounds: bounds)
            }
        }
        .task {
            // No motion to watch: give the stills a moment, then hand back.
            guard let onFinish else { return }
            // A dismissed view's task is cancelled: then it must not close a newer demo.
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            onFinish()
        }
    }
}

/// One pose of the ghost: soft, thick limbs and a head, the judged joints ringed in the accent colour.
struct GhostFigure: View {
    let frame: PoseFrame?
    let highlighted: Set<Landmark>
    /// The rep's extent in image space (x × aspect); the figure is fitted to it.
    var bounds: CGRect? = nil

    private static let limbs: [(Joint, Joint)] = [
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftShoulder, .rightShoulder), (.leftHip, .rightHip),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]

    var body: some View {
        Canvas { context, size in
            guard let frame else { return }
            let a = frame.aspectRatio
            let box = bounds ?? CGRect(x: 0, y: 0, width: a, height: 1)
            // Fit the rep's box into the view with a margin for the head and joint rings, centred.
            let inset = min(size.width, size.height) * 0.12
            let fit = min((size.width - 2 * inset) / box.width, (size.height - 2 * inset) / box.height)
            let origin = CGPoint(x: (size.width - box.width * fit) / 2, y: (size.height - box.height * fit) / 2)
            func point(_ j: Joint) -> CGPoint? {
                frame.keypoints[j].map { CGPoint(x: origin.x + ($0.position.x * a - box.minX) * fit,
                                                 y: origin.y + ($0.position.y - box.minY) * fit) }
            }
            let scale = min(size.width, size.height / 1.6) / 100
            let limbWidth = max(8, 7 * scale)

            var body = Path()
            for (a, b) in Self.limbs {
                guard let pa = point(a), let pb = point(b) else { continue }
                body.move(to: pa)
                body.addLine(to: pb)
            }
            // Neck to head.
            if let l = point(.leftShoulder), let r = point(.rightShoulder), let nose = point(.nose) {
                let neck = CGPoint(x: (l.x + r.x) / 2, y: (l.y + r.y) / 2)
                body.move(to: neck)
                body.addLine(to: CGPoint(x: (neck.x + nose.x) / 2, y: (neck.y + nose.y) / 2))
                let headR = limbWidth * 1.1
                context.fill(Path(ellipseIn: CGRect(x: nose.x - headR, y: nose.y - headR, width: headR * 2, height: headR * 2)),
                             with: .color(Theme.ghost))
            }
            context.stroke(body, with: .color(Theme.ghost),
                           style: StrokeStyle(lineWidth: limbWidth, lineCap: .round, lineJoin: .round))

            // Left and right joints often coincide side-on: ring each spot once.
            var ringed: [CGPoint] = []
            for joint in Joint.allCases where highlighted.contains(joint.landmark) {
                guard let p = point(joint), !ringed.contains(where: { hypot($0.x - p.x, $0.y - p.y) < 2 }) else { continue }
                ringed.append(p)
                let r = limbWidth * 0.75
                context.fill(Path(ellipseIn: CGRect(x: p.x - r * 2, y: p.y - r * 2, width: r * 4, height: r * 4)),
                             with: .color(Theme.accent.opacity(0.22)))
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                             with: .color(Theme.accent))
            }
        }
        .allowsHitTesting(false)
    }
}
