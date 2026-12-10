import Foundation

/// Pure geometry on aspect-corrected, y-down points. All angles are in degrees.
public enum Geometry {
    static let epsilon = 1e-9

    /// Interior angle at `vertex` between the rays to `a` and `c`, 0...180.
    public static func angle(_ a: Vec2, vertex b: Vec2, _ c: Vec2) -> Double? {
        let v1 = a - b, v2 = c - b
        let l1 = v1.length, l2 = v2.length
        guard l1 > epsilon, l2 > epsilon else { return nil }
        let cosine = max(-1, min(1, v1.dot(v2) / (l1 * l2)))
        return acos(cosine) * 180 / .pi
    }

    /// Angle between the segment `from -> to` and straight up, 0...180.
    /// 0 means `to` is directly above `from`; 90 means level; 180 means directly below.
    public static func inclinationFromVertical(from: Vec2, to: Vec2) -> Double? {
        angleBetween(to - from, Vec2(0, -1))
    }

    /// Angle between the segment and the horizontal, 0...90, independent of direction.
    public static func inclinationFromHorizontal(from: Vec2, to: Vec2) -> Double? {
        guard let v = inclinationFromVertical(from: from, to: to) else { return nil }
        return abs(90 - v)
    }

    /// Signed perpendicular distance of `point` from the line `a -> c`, divided by |ac|.
    /// Positive means the point is below the line (toward the floor in a normal camera
    /// setup), whichever way the person faces. Meant for roughly horizontal lines such as
    /// shoulder-hip-ankle in a plank.
    public static func lineDeviation(_ point: Vec2, lineFrom a: Vec2, to c: Vec2) -> Double? {
        let line = c - a
        let lengthSquared = line.dot(line)
        guard lengthSquared > epsilon else { return nil }
        let orientation: Double = line.x >= 0 ? 1 : -1
        return line.cross(point - a) / lengthSquared * orientation
    }

    public static func distance(_ a: Vec2, _ b: Vec2) -> Double { (a - b).length }

    static func angleBetween(_ u: Vec2, _ v: Vec2) -> Double? {
        let lu = u.length, lv = v.length
        guard lu > epsilon, lv > epsilon else { return nil }
        let cosine = max(-1, min(1, u.dot(v) / (lu * lv)))
        return acos(cosine) * 180 / .pi
    }
}
