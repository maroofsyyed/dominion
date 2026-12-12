import Foundation

/// Turns a pose frame into the named metrics of an exercise spec.
public struct MetricEvaluator: Sendable {
    public var minConfidence: Double

    public init(minConfidence: Double = 0.3) {
        self.minConfidence = minConfidence
    }

    public func evaluate(_ metrics: [String: MetricSpec], in frame: PoseFrame) -> [String: Double] {
        var values: [String: Double] = [:]
        for (name, spec) in metrics {
            if let v = evaluate(spec, in: frame) { values[name] = v }
        }
        return values
    }

    public func evaluate(_ metric: MetricSpec, in frame: PoseFrame) -> Double? {
        switch metric.kind {
        case .widthRatio:
            guard metric.points.count == 2,
                  let top = width(metric.points[0], frame),
                  let bottom = width(metric.points[1], frame),
                  bottom > Geometry.epsilon else { return nil }
            return top / bottom
        case .tilt:
            guard let l = metric.points.first,
                  let a = point(l, .left, frame), let b = point(l, .right, frame) else { return nil }
            return Geometry.inclinationFromHorizontal(from: a, to: b)
        case .crossVerticalGap:
            guard metric.points.count == 2,
                  let aL = point(metric.points[0], .left, frame), let aR = point(metric.points[0], .right, frame),
                  let s = midpoint(.shoulder, frame), let h = midpoint(.hip, frame) else { return nil }
            let torso = Geometry.distance(s, h)
            guard torso > Geometry.epsilon else { return nil }
            // y points down: the lifted side's landmark is the higher one (smaller y).
            let liftedIsLeft = aL.y < aR.y
            guard let other = point(metric.points[1], liftedIsLeft ? .right : .left, frame) else { return nil }
            return abs((liftedIsLeft ? aL : aR).y - other.y) / torso
        default:
            break
        }

        switch metric.side {
        case .left:
            return compute(metric, frame) { point($0, .left, frame) }
        case .right:
            return compute(metric, frame) { point($0, .right, frame) }
        case .mid:
            return compute(metric, frame) { midpoint($0, frame) }
        case .visible:
            let ordered = Side.allCases.sorted { sideConfidence(metric, $0, frame) > sideConfidence(metric, $1, frame) }
            for side in ordered {
                if let v = compute(metric, frame, { point($0, side, frame) }) { return v }
            }
            return nil
        case .mean, .min, .max:
            let values = Side.allCases.compactMap { side in compute(metric, frame) { point($0, side, frame) } }
            guard !values.isEmpty else { return nil }
            switch metric.side {
            case .min: return values.min()
            case .max: return values.max()
            default: return values.reduce(0, +) / Double(values.count)
            }
        }
    }

    // MARK: - Helpers

    private func point(_ landmark: Landmark, _ side: Side, _ frame: PoseFrame) -> Vec2? {
        guard let k = frame.point(Joint.resolve(landmark, side)), k.confidence >= minConfidence else { return nil }
        return k.position
    }

    private func midpoint(_ landmark: Landmark, _ frame: PoseFrame) -> Vec2? {
        guard landmark.isPaired else { return point(landmark, .left, frame) }
        guard let a = point(landmark, .left, frame), let b = point(landmark, .right, frame) else { return nil }
        return .midpoint(a, b)
    }

    private func width(_ landmark: Landmark, _ frame: PoseFrame) -> Double? {
        guard let a = point(landmark, .left, frame), let b = point(landmark, .right, frame) else { return nil }
        return Geometry.distance(a, b)
    }

    /// Lowest keypoint confidence among the metric's points on one side; -1 when one is missing.
    private func sideConfidence(_ metric: MetricSpec, _ side: Side, _ frame: PoseFrame) -> Double {
        var lowest = 1.0
        for l in metric.points + (metric.normalizeBy ?? []) {
            guard let k = frame.point(Joint.resolve(l, side)) else { return -1 }
            lowest = min(lowest, k.confidence)
        }
        return lowest
    }

    private func compute(_ metric: MetricSpec, _ frame: PoseFrame, _ resolve: (Landmark) -> Vec2?) -> Double? {
        let pts = metric.points.map(resolve)
        guard !pts.contains(where: { $0 == nil }) else { return nil }
        let p = pts.compactMap { $0 }
        switch metric.kind {
        case .angle:
            guard p.count == 3 else { return nil }
            return Geometry.angle(p[0], vertex: p[1], p[2])
        case .inclination:
            guard p.count == 2 else { return nil }
            switch metric.reference ?? .vertical {
            case .vertical: return Geometry.inclinationFromVertical(from: p[0], to: p[1])
            case .horizontal: return Geometry.inclinationFromHorizontal(from: p[0], to: p[1])
            }
        case .lineDeviation:
            guard p.count == 3 else { return nil }
            return Geometry.lineDeviation(p[1], lineFrom: p[0], to: p[2])
        case .verticalOffset:
            guard p.count == 2 else { return nil }
            let norm: Double?
            let normalizer = metric.normalizeBy ?? [.shoulder, .hip]
            if normalizer.count == 1 {
                norm = width(normalizer[0], frame)
            } else if normalizer.count == 2, let a = resolve(normalizer[0]), let b = resolve(normalizer[1]) {
                norm = Geometry.distance(a, b)
            } else {
                norm = nil
            }
            guard let n = norm, n > Geometry.epsilon else { return nil }
            // y points down, so "a above b" means a.y < b.y.
            return (p[1].y - p[0].y) / n
        case .widthRatio, .tilt, .crossVerticalGap:
            return nil
        }
    }
}
