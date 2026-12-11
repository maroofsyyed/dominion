import FormEngine
import SwiftUI

/// Between exercises in a guided session: what's next, a short rest, and the ghost coach showing it.
struct UpNextView: View {
    let spec: ExerciseSpec
    let plan: SessionPlan
    let ghost: GhostReference?
    let onStart: () -> Void
    let onStop: () -> Void
    static let rest = 60
    @State private var left = UpNextView.rest
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Up next").font(Theme.caption.weight(.semibold)).foregroundStyle(Theme.accent).textCase(.uppercase)
            Text(spec.name).font(Theme.display(36)).fixedSize(horizontal: false, vertical: true)
            Text(plan.label).font(Theme.title).foregroundStyle(Theme.textSecondary).monospacedDigit()
            if let ghost {
                GhostCoachView(reference: ghost, spec: spec)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Spacer()
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Rest").font(Theme.body).foregroundStyle(Theme.textSecondary)
                Text(String(format: "%d:%02d", left / 60, left % 60))
                    .font(Theme.display(44)).monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .snappy, value: left)
                    .accessibilityLabel("\(left) seconds of rest left")
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("upNextRest")
            Button(action: onStart) {
                Text("Start now").font(Theme.title).foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 60).background(Theme.accent, in: Capsule())
            }
            .accessibilityIdentifier("upNextStart")
            Button("Stop for today", action: onStop)
                .font(Theme.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("upNextStop")
        }
        .padding(24)
        .background(Theme.background.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("upNext")
        .task {
            // Starts by itself when rest is over, like rest between sets.
            while left > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                left -= 1
            }
            Feedback.shared.play(.restOver)
            onStart()
        }
    }
}

/// After the first session: the baseline, from measured numbers only. Private: nothing to share.
struct RevealView: View {
    let reveal: SessionReveal
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 44)).foregroundStyle(Theme.accent)
                Text("Your baseline is set.").font(Theme.display(32)).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    tile("\(reveal.totalReps)", "reps")
                    tile("\(reveal.cleanReps)", "clean")
                    tile("\(reveal.bestCleanStreak)", "best clean streak")
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("What we'll work on").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    Text(reveal.focusFault ?? "Clean across the board. We'll add reps next time.")
                        .font(Theme.title)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("revealFocus")
                VStack(alignment: .leading, spacing: 10) {
                    Text("Today's numbers").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    ForEach(reveal.baselines, id: \.exerciseName) { b in
                        HStack {
                            Text(b.exerciseName).font(Theme.body.weight(.semibold))
                            Spacer()
                            Text(b.value).font(Theme.body).monospacedDigit().foregroundStyle(Theme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Text("Next time I'll compare every rep with these.").font(Theme.body).foregroundStyle(Theme.textSecondary)
                Button { dismiss() } label: {
                    Text("Done").font(Theme.title).foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 56).background(Theme.accent, in: Capsule())
                }
                .accessibilityIdentifier("revealDone")
            }
            .padding(24)
        }
        .background(Theme.background)
        .presentationBackground(Theme.background)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reveal")
        .onAppear { Feedback.shared.play(.personalBest) }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.display(30)).monospacedDigit().fixedSize()
            Text(label).font(Theme.caption).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

extension SessionReveal: Identifiable {
    public var id: String { "\(totalReps)-\(cleanReps)-\(bestCleanStreak)-\(baselines.count)" }
}
