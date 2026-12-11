import SwiftUI

/// Debug overlay: live pipeline latency against the budgets in docs/ARCHITECTURE.md.
struct LatencyHUD: View {
    let snapshot: LatencyMonitor.Snapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            row("fps", snapshot.fps.isNaN ? "—" : String(format: "%.0f", snapshot.fps), ok: snapshot.fps >= 25)
            row("pose p95", ms(snapshot.poseP95), ok: snapshot.poseP95 <= LatencyMonitor.Snapshot.poseBudget)
            row("engine p95", ms(snapshot.engineP95), ok: snapshot.engineP95 <= LatencyMonitor.Snapshot.engineBudget)
            row("main hop p95", ms(snapshot.hopP95), ok: snapshot.hopP95 <= LatencyMonitor.Snapshot.hopBudget)
            row("total p50", ms(snapshot.totalP50), ok: snapshot.totalP50 <= LatencyMonitor.Snapshot.totalBudget)
            row("total p95", ms(snapshot.totalP95), ok: snapshot.totalP95 <= LatencyMonitor.Snapshot.totalBudget)
        }
        .font(Theme.mono)
        .padding(8)
        .background(Theme.scrim, in: RoundedRectangle(cornerRadius: 10))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("latencyHUD")
    }

    private func ms(_ v: Double) -> String { v.isNaN ? "—" : String(format: "%.1f ms", v) }

    private func row(_ label: String, _ value: String, ok: Bool) -> some View {
        HStack(spacing: 6) {
            Circle().fill(ok ? Theme.accent : Theme.color(for: .critical)).frame(width: 6, height: 6)
            Text(label).foregroundStyle(.white.opacity(0.85)).fixedSize()
            Spacer(minLength: 8)
            Text(value).foregroundStyle(.white).fixedSize()
        }
        .frame(minWidth: 170)
    }
}
