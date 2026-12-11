import AVFoundation
import FormEngine
import SwiftUI

/// Day one, one idea per screen: welcome (the ghost coach doing a clean squat) → personalise in four
/// taps (goal, level, days, focus) → the safety questions → the camera primer. Also reused from Settings
/// and the list to update the health answers (`startAtQuestions`), which skips everything else.
struct OnboardingView: View {
    let onDone: (ScreeningRecord) -> Void
    let library: ExerciseLibrary?

    @State private var page: Page
    @State private var answers: [String: Bool]
    @State private var goal: TrainingProfile.Goal?
    @State private var level: TrainingProfile.Level?
    @State private var days: Int?
    @State private var record: ScreeningRecord?
    private let firstRun: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `startAtQuestions` jumps straight to the health questions, for updating answers later.
    init(startAtQuestions: Bool = false, library: ExerciseLibrary? = nil,
         onDone: @escaping (ScreeningRecord) -> Void) {
        self.onDone = onDone
        self.library = library
        self.firstRun = !startAtQuestions
        _page = State(initialValue: startAtQuestions ? .questions : .welcome)
        _answers = State(initialValue: AppData.screening?.answers ?? [:])
    }

    enum Page: Hashable { case welcome, goal, level, days, focus, questions, advice, camera }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch page {
            case .welcome: welcome
            case .goal:
                choices(step: 1, title: "What are you training for?", options: TrainingProfile.Goal.allCases.map {
                    ($0.rawValue, label(for: $0), detail(for: $0))
                }) { key in goal = TrainingProfile.Goal(rawValue: key); page = .level }
            case .level:
                choices(step: 2, title: "How much do you train now?", options: TrainingProfile.Level.allCases.map {
                    ($0.rawValue, label(for: $0), detail(for: $0))
                }) { key in level = TrainingProfile.Level(rawValue: key); page = .days }
            case .days:
                choices(step: 3, title: "How many days a week?", options: TrainingProfile.dayChoices.map {
                    ("\($0)", "\($0) days", $0 == 3 ? "A good place to start" : nil)
                }) { key in days = Int(key); page = .focus }
            case .focus:
                choices(step: 4, title: "Where should we start?", options: TrainingProfile.Focus.allCases.map {
                    ($0.rawValue, label(for: $0), nil)
                }) { key in
                    if let goal, let level, let days, let focus = TrainingProfile.Focus(rawValue: key) {
                        AppData.profile = TrainingProfile(goal: goal, level: level, daysPerWeek: days, focus: focus)
                    }
                    page = .questions
                }
            case .questions: questions
            case .advice: advice
            case .camera: camera
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: page)
        // A container: its own element, so the controls inside keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("onboarding")
    }

    // MARK: - Welcome

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let ghost = GhostReference.bundled("squat"), let squat = library?["squat"] {
                GhostCoachView(reference: ghost, spec: squat)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Spacer()
            }
            Text("Dominion").font(Theme.display(44))
            Text("Your form coach. Out loud, in real time.")
                .font(Theme.title)
                .fixedSize(horizontal: false, vertical: true)
            Label("Video never leaves your phone.", systemImage: "lock.fill")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            primaryButton("Get started", id: "getStarted") { page = .goal }
            Text("Dominion coaches technique for fitness. It isn't medical advice.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }

    // MARK: - Personalise (one tap per page)

    private func choices(step: Int, title: String, options: [(String, String, String?)],
                         pick: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button { page = previous(of: page) } label: {
                    Image(systemName: "chevron.left").font(.headline).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Back")
                .accessibilityIdentifier("onboardingBack")
                Spacer()
                Text("\(step) of 4").font(Theme.caption).foregroundStyle(Theme.textSecondary)
            }
            Text(title).font(Theme.display(32)).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            ForEach(options, id: \.0) { key, label, detail in
                Button {
                    Feedback.shared.play(.selection, soundOn: false)
                    pick(key)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(label).font(Theme.title)
                        if let detail { Text(detail).font(Theme.caption).foregroundStyle(Theme.textSecondary) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("choice-\(key)")
            }
            Spacer()
        }
        .padding(24)
    }

    private func previous(of page: Page) -> Page {
        switch page {
        case .goal: return .welcome
        case .level: return .goal
        case .days: return .level
        case .focus: return .days
        default: return .welcome
        }
    }

    private func label(for g: TrainingProfile.Goal) -> String {
        switch g { case .strength: return "Build strength"; case .mobility: return "Move better"; case .both: return "Both" }
    }
    private func detail(for g: TrainingProfile.Goal) -> String {
        switch g {
        case .strength: return "Squats, push-ups, lunges"
        case .mobility: return "Range and control"
        case .both: return "A bit of each"
        }
    }
    private func label(for l: TrainingProfile.Level) -> String {
        switch l { case .new: return "New to this"; case .regular: return "I train sometimes"; case .advanced: return "I train a lot" }
    }
    private func detail(for l: TrainingProfile.Level) -> String {
        switch l {
        case .new: return "We'll start with 6 reps"
        case .regular: return "We'll start with 8 reps"
        case .advanced: return "We'll start with 12 reps"
        }
    }
    private func label(for f: TrainingProfile.Focus) -> String {
        switch f { case .lower: return "Legs and hips"; case .upper: return "Arms and chest"; case .core: return "Core"; case .fullBody: return "Full body" }
    }

    // MARK: - Safety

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
                finish(ScreeningRecord(answers: answers, acknowledgedAdvice: true))
            }
            Button("Change my answers") { page = .questions }
                .font(Theme.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("changeAnswers")
        }
        .padding(24)
    }

    // MARK: - Camera primer (before the system prompt)

    private var camera: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            Image(systemName: "camera.viewfinder").font(.system(size: 44)).foregroundStyle(Theme.accent)
            Text("I watch through the camera").font(Theme.title)
            VStack(alignment: .leading, spacing: 16) {
                primerStep(1, "iphone.gen3", "Prop your phone at hip height, screen facing you.")
                primerStep(2, "figure.walk", "Step back about 2.5 m.")
                primerStep(3, "figure.stand", "Stand side-on so I can see your whole body.")
            }
            Label("Video never leaves your phone. Only numbers are saved.", systemImage: "lock.fill")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            primaryButton("Allow camera", id: "allowCamera") { requestCamera() }
        }
        .padding(24)
    }

    private func primerStep(_ n: Int, _ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text("\(n)").font(Theme.title).foregroundStyle(Theme.accent).frame(width: 24)
            Image(systemName: symbol).font(.title3).foregroundStyle(.white.opacity(0.8)).frame(width: 28)
            Text(text).font(Theme.body).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Asks only now, after showing why. Whatever the answer, carry on: a refusal shows its own way
    /// back (Open Settings) on the workout screen.
    private func requestCamera() {
        guard let record else { return }
        #if DEBUG
        if DemoMode.isActive {
            onDone(record)
            return
        }
        #endif
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { _ in
                DispatchQueue.main.async { onDone(record) }
            }
        } else {
            onDone(record)
        }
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
            finish(record)
        }
    }

    /// First run continues to the camera primer; updating answers is done here.
    private func finish(_ record: ScreeningRecord) {
        if firstRun, AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
            self.record = record
            page = .camera
        } else {
            onDone(record)
        }
    }

    private func binding(for id: String) -> Binding<Bool?> {
        Binding(get: { answers[id] }, set: { answers[id] = $0 })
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
