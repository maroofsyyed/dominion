import FormEngine
import SwiftUI

/// First launch: what Dominion does, the privacy promise, then the safety questions.
/// Also reused from the exercise list to update answers.
struct OnboardingView: View {
    let onDone: (ScreeningRecord) -> Void

    @State private var page: Page
    @State private var answers: [String: Bool]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `startAtQuestions` skips the welcome page, for updating answers later.
    init(startAtQuestions: Bool = false, onDone: @escaping (ScreeningRecord) -> Void) {
        self.onDone = onDone
        _page = State(initialValue: startAtQuestions ? .questions : .welcome)
        _answers = State(initialValue: AppData.screening?.answers ?? [:])
    }

    enum Page { case welcome, questions, advice }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch page {
            case .welcome: welcome
            case .questions: questions
            case .advice: advice
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: page)
        // A container: its own element, so the controls inside keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding")
    }

    // MARK: - Pages

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            Text("Dominion").font(Theme.display(48))
            VStack(alignment: .leading, spacing: 20) {
                promise("figure.strengthtraining.traditional", "Counts every rep and times every hold.")
                promise("waveform", "Tells you the one thing to fix, out loud, while you move.")
                promise("chart.line.uptrend.xyaxis", "Tracks your range and reps from session to session.")
                promise("lock.fill", "Video never leaves your phone. Only numbers are saved.")
            }
            Text("Dominion coaches technique for fitness. It isn't medical advice.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            primaryButton("Get started", id: "getStarted") { page = .questions }
        }
        .padding(24)
    }

    private var questions: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Before you train").font(Theme.title)
                    Text("Seven quick questions. Your answers stay on this phone.")
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                    ForEach(SafetyGuard.screeningQuestions) { q in
                        QuestionRow(id: q.id, text: q.text, answer: binding(for: q.id))
                    }
                }
                .padding(24)
            }
            primaryButton("Continue", id: "continueButton", enabled: allAnswered) { finishQuestions() }
                .padding(24)
        }
    }

    private var advice: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer()
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.color(for: .warning))
            Text("Check in with a professional first").font(Theme.title)
            Text(SafetyGuard.screeningAdvice)
                .font(Theme.body)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Text("If anything hurts during a set, stop. After every set I'll ask how it felt.")
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            primaryButton("I understand, continue", id: "acknowledgeAdvice") {
                onDone(ScreeningRecord(answers: answers, acknowledgedAdvice: true))
            }
            Button("Change my answers") { page = .questions }
                .font(Theme.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("changeAnswers")
        }
        .padding(24)
    }

    // MARK: - Pieces

    private var allAnswered: Bool {
        SafetyGuard.screeningQuestions.allSatisfy { answers[$0.id] != nil }
    }

    private func finishQuestions() {
        let record = ScreeningRecord(answers: answers)
        if case .checkWithProfessional = record.outcome {
            page = .advice
        } else {
            onDone(record)
        }
    }

    private func binding(for id: String) -> Binding<Bool?> {
        Binding(get: { answers[id] }, set: { answers[id] = $0 })
    }

    private func promise(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 28)
            Text(text).font(Theme.body).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func primaryButton(_ title: String, id: String, enabled: Bool = true,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body.weight(.semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Theme.accent.opacity(enabled ? 1 : 0.35), in: Capsule())
        }
        .disabled(!enabled)
        .accessibilityIdentifier(id)
    }
}

private struct QuestionRow: View {
    let id: String
    let text: String
    @Binding var answer: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).font(Theme.body).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                choice("No", value: false)
                choice("Yes", value: true)
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
    }

    private func choice(_ title: String, value: Bool) -> some View {
        let selected = answer == value
        return Button { answer = value } label: {
            Text(title)
                .font(Theme.body.weight(.semibold))
                .foregroundStyle(selected ? Theme.onAccent : .white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Theme.accent : Theme.surfaceRaised, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title): \(text)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("answer-\(id)-\(value ? "yes" : "no")")
    }
}
