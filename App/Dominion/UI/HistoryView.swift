import Charts
import FormEngine
import SwiftUI

/// Progress for one exercise across sessions: Hinge TrueMotion-style range of motion over time,
/// plus reps (or hold time). Numbers come from the on-device history store only.
struct HistoryView: View {
    let spec: ExerciseSpec
    @Environment(\.dismiss) private var dismiss
    @State private var points: [SessionPoint] = []
    @State private var selectedDay: Date?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if points.isEmpty {
                        ContentUnavailableView("No sets yet", systemImage: "chart.line.uptrend.xyaxis",
                                               description: Text("Finish a set of \(spec.name.lowercased()) and it shows up here."))
                    } else {
                        hero
                        if hasRange { rangeChart }
                        volumeChart
                        table
                    }
                }
                .padding(Theme.padding)
            }
            // A container: its own element, so the controls inside keep their own identifiers.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("historyView")
            .background(Theme.background)
            .navigationTitle(spec.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.accessibilityIdentifier("historyDone") }
            }
            .task { points = SessionHistory.sessions(AppData.history.records(for: spec.id), exercise: spec) }
        }
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heroValue)
                .font(Theme.display(56))
                .monospacedDigit()
            Text(heroLabel).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            if let headline = SessionHistory.headline(points, exercise: spec) {
                Label(headline, systemImage: "chart.line.uptrend.xyaxis")
                    .font(Theme.body.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 6)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var hasRange: Bool { points.contains { $0.bestRange != nil } && rangeIsAngle }

    private var rangeIsAngle: Bool {
        guard let metric = spec.reps?.metric else { return false }
        return spec.metrics[metric]?.kind == .angle
    }

    private var heroValue: String {
        if spec.mode == .hold { return "\(Int((points.map(\.bestHold).max() ?? 0).rounded())) s" }
        if hasRange, let best = bestRange { return "\(Int(best.rounded()))°" }
        return "\(points.map(\.bestReps).max() ?? 0)"
    }

    private var heroLabel: String {
        if spec.mode == .hold { return "longest hold" }
        if hasRange { return "best \(spec.reps?.metric ?? "") angle · \(spec.rangeIncreasesTowardPeak ? "higher" : "lower") is more range" }
        return "most reps in a set"
    }

    private var bestRange: Double? {
        let ranges = points.compactMap(\.bestRange)
        return spec.rangeIncreasesTowardPeak ? ranges.max() : ranges.min()
    }

    // MARK: - Charts (one measure per chart, one series each, so no legend)

    private var rangeChart: some View {
        chartCard(id: "rangeChart", selection: selected { $0.bestRange.map { "\(Int($0.rounded()))°" } },
                  title: "Range of motion", caption: "Best \(spec.reps?.metric ?? "") angle each session. Up is more range.") {
            Chart {
                ForEach(points.filter { $0.bestRange != nil }) { p in
                    LineMark(x: .value("Day", p.day, unit: .day), y: .value("Angle", p.bestRange ?? 0))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .foregroundStyle(Theme.accent)
                    PointMark(x: .value("Day", p.day, unit: .day), y: .value("Angle", p.bestRange ?? 0))
                        .symbolSize(64)
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel(p.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .accessibilityValue("\(Int((p.bestRange ?? 0).rounded())) degrees")
                }
                selectionRule(value: { p in p.bestRange.map { "\(Int($0.rounded()))°" } })
            }
            // A squat's knee angle gets smaller as range grows: flip so up always means more range.
            .chartYScale(domain: .automatic(includesZero: false, reversed: !spec.rangeIncreasesTowardPeak))
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Theme.surfaceRaised)
                    AxisValueLabel()
                }
            }
        }
    }

    private var volumeChart: some View {
        let isHold = spec.mode == .hold
        return chartCard(id: "volumeChart", selection: selected { isHold ? "\(Int($0.bestHold.rounded())) s" : "\($0.bestReps) reps" }, title: isHold ? "Longest hold" : "Best set",
                         caption: isHold ? "Seconds, longest hold each session." : "Most reps in one set each session.") {
            Chart {
                ForEach(points) { p in
                    BarMark(x: .value("Day", p.day, unit: .day),
                            y: .value(isHold ? "Seconds" : "Reps", isHold ? p.bestHold : Double(p.bestReps)),
                            width: .ratio(0.5))
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                        .foregroundStyle(Theme.accent.opacity(selectedDay == nil || selectedDay == p.day ? 1 : 0.4))
                        .accessibilityLabel(p.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .accessibilityValue(isHold ? "\(Int(p.bestHold.rounded())) seconds" : "\(p.bestReps) reps")
                }
                selectionRule(value: { p in isHold ? "\(Int(p.bestHold.rounded())) s" : "\(p.bestReps) reps" })
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Theme.surfaceRaised)
                    AxisValueLabel()
                }
            }
        }
    }

    /// Tap or drag across a chart to read one session's value.
    @ChartContentBuilder
    private func selectionRule(value: (SessionPoint) -> String?) -> some ChartContent {
        if let day = selectedDay, let p = points.first(where: { $0.day == day }), let text = value(p) {
            RuleMark(x: .value("Day", p.day, unit: .day))
                .foregroundStyle(Theme.textSecondary.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                    VStack(spacing: 2) {
                        Text(text).font(Theme.body.weight(.semibold)).monospacedDigit()
                        Text(p.day, format: .dateTime.day().month()).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    }
                    .padding(8)
                    .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                }
        }
    }

    /// "Wed 9 Dec · 100°" for the selected session, read by VoiceOver and shown under the chart.
    private func selected(_ value: (SessionPoint) -> String?) -> String? {
        guard let day = selectedDay, let p = points.first(where: { $0.day == day }), let v = value(p) else { return nil }
        return p.day.formatted(.dateTime.weekday(.abbreviated).day().month()) + " · " + v
    }

    private func chartCard<C: View>(id: String, selection: String? = nil, title: String, caption: String,
                                    @ViewBuilder chart: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.body.weight(.semibold))
            Text(caption).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            chart()
                .chartXSelection(value: Binding(
                    get: { selectedDay },
                    set: { newValue in
                        selectedDay = newValue.flatMap { d in points.min { abs($0.day.timeIntervalSince(d)) < abs($1.day.timeIntervalSince(d)) }?.day }
                    }))
                // A tap selects a session as well as a drag (the default needs a drag).
                .chartGesture { proxy in
                    DragGesture(minimumDistance: 0).onChanged { proxy.selectXValue(at: $0.location.x) }
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: tickStride)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
                .frame(height: 180)
                // A container: its marks keep their own day-and-value labels.
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(id)
                // Each mark reads its day and value, and VoiceOver offers the chart as an audio graph.
            if let selection {
                Text(selection)
                    .font(Theme.body.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityIdentifier("chartSelection")
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
    }

    /// About four date labels across the span, however far apart the sessions are.
    private var tickStride: Int {
        guard let first = points.first?.day, let last = points.last?.day else { return 1 }
        let days = Int((last.timeIntervalSince(first) / 86_400).rounded())
        return max(1, days / 4)
    }

    // MARK: - Table (the accessible view of the same data)

    private var table: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Sessions").font(Theme.body.weight(.semibold)).padding(.bottom, 8)
            ForEach(points.reversed()) { p in
                HStack {
                    Text(p.day, format: .dateTime.weekday(.abbreviated).day().month())
                    Spacer()
                    Text(rowValue(p)).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    if p.discomfort {
                        Image(systemName: "hand.raised.fill")
                            .foregroundStyle(Theme.color(for: .warning))
                            .accessibilityLabel("Discomfort reported")
                    }
                }
                .font(Theme.body)
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
                Divider().overlay(Theme.surfaceRaised)
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func rowValue(_ p: SessionPoint) -> String {
        if spec.mode == .hold { return "\(Int(p.bestHold.rounded())) s best · \(p.sets) set\(p.sets == 1 ? "" : "s")" }
        var parts = ["\(p.totalReps) reps in \(p.sets) set\(p.sets == 1 ? "" : "s")"]
        if rangeIsAngle, let r = p.bestRange { parts.append("\(Int(r.rounded()))°") }
        if let c = p.cleanRate { parts.append("\(Int((c * 100).rounded()))% clean") }
        if let streak = p.bestCleanStreak, streak >= 2 { parts.append("best streak \(streak)") }
        if p.bonusReps > 0 { parts.append("+\(p.bonusReps) bonus") }
        return parts.joined(separator: " · ")
    }
}
