import Foundation

public struct SpecValidationError: Error, CustomStringConvertible, Sendable {
    public let exerciseID: String
    public let issues: [String]
    public var description: String { "\(exerciseID): " + issues.joined(separator: "; ") }
}

extension ExerciseSpec {
    /// Every problem found in the spec. An empty array means the spec is usable.
    public func validationIssues() -> [String] {
        var issues: [String] = []
        if id.isEmpty { issues.append("id is empty") }
        if metrics.isEmpty { issues.append("no metrics") }

        for (name, metric) in metrics.sorted(by: { $0.key < $1.key }) {
            let expected: Int
            switch metric.kind {
            case .angle, .lineDeviation: expected = 3
            case .inclination, .widthRatio, .verticalOffset, .crossVerticalGap: expected = 2
            case .tilt: expected = 1
            }
            if metric.points.count != expected {
                issues.append("metric \(name): \(metric.kind.rawValue) needs \(expected) points, has \(metric.points.count)")
            }
            if metric.kind == .inclination, metric.reference == nil {
                issues.append("metric \(name): inclination needs a reference")
            }
            if metric.kind == .widthRatio || metric.kind == .tilt || metric.kind == .crossVerticalGap,
               metric.points.contains(where: { !$0.isPaired }) {
                issues.append("metric \(name): \(metric.kind.rawValue) needs paired landmarks")
            }
            if let norm = metric.normalizeBy {
                if metric.kind != .verticalOffset { issues.append("metric \(name): normalizeBy only applies to verticalOffset") }
                if norm.count == 1, !norm[0].isPaired { issues.append("metric \(name): width normalizer must be paired") }
                if norm.isEmpty || norm.count > 2 { issues.append("metric \(name): normalizeBy needs 1 or 2 landmarks") }
            }
        }

        func checkCondition(_ c: Condition, _ context: String) {
            if metrics[c.metric] == nil { issues.append("\(context) references unknown metric \(c.metric)") }
            if c.min == nil, c.max == nil { issues.append("\(context) on \(c.metric) has no bounds") }
            if let lo = c.min, let hi = c.max, lo > hi { issues.append("\(context) on \(c.metric) has min > max") }
        }

        switch mode {
        case .reps:
            if hold != nil { issues.append("reps exercise has a hold section") }
            if let reps {
                if metrics[reps.metric] == nil { issues.append("reps metric \(reps.metric) is unknown") }
                if reps.start == reps.peak { issues.append("reps start equals peak") }
                for c in reps.gate ?? [] { checkCondition(c, "gate") }
            } else {
                issues.append("reps exercise has no reps section")
            }
        case .hold:
            if reps != nil { issues.append("hold exercise has a reps section") }
            if let hold {
                if hold.conditions.isEmpty { issues.append("hold has no conditions") }
                for c in hold.conditions { checkCondition(c, "hold condition") }
            } else {
                issues.append("hold exercise has no hold section")
            }
        }

        var faultIDs = Set<String>()
        for fault in faults {
            if !faultIDs.insert(fault.id).inserted { issues.append("duplicate fault id \(fault.id)") }
            if metrics[fault.metric] == nil { issues.append("fault \(fault.id) references unknown metric \(fault.metric)") }
            if fault.above == nil, fault.below == nil { issues.append("fault \(fault.id) has no threshold") }
            if fault.cue.isEmpty { issues.append("fault \(fault.id) has no cue") }
            if mode == .hold, fault.phases != nil { issues.append("fault \(fault.id): phases only apply to reps") }
            if fault.phases?.contains(.setup) == true { issues.append("fault \(fault.id): setup phase is never checked") }
        }
        return issues
    }

    public func validate() throws {
        let issues = validationIssues()
        if !issues.isEmpty { throw SpecValidationError(exerciseID: id, issues: issues) }
    }
}
