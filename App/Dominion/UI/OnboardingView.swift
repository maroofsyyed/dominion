import AVFoundation
import FormEngine
import Speech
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
    @State private var name = ""
    @State private var focus: TrainingProfile.Focus?
    @State private var equipment: Set<Equipment> = []
    @FocusState private var nameFocused: Bool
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

    enum Page: Hashable {
        case welcome, name, goal, level, days, focus, equipment, questions, advice, camera, phoneSetup, voice, plan
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch page {
            case .welcome: welcome
            case .name: namePage
            case .goal:
                choices(.goal, title: "What are you training for?", subtitle: "I'll shape your first week around it.",
                        options: goalOptions, selected: goal?.rawValue) { key in
                    goal = TrainingProfile.Goal(rawValue: key); page = .level
                }
            case .level:
                choices(.level, title: "How much do you train now?", subtitle: "So the first targets feel right.",
                        options: levelOptions, selected: level?.rawValue) { key in
                    level = TrainingProfile.Level(rawValue: key); page = .days
                }
            case .days:
                choices(.days, title: "How many days a week?", subtitle: "Your streak follows your rhythm.",
                        options: dayOptions, selected: days.map(String.init)) { key in
                    days = Int(key); page = .focus
                }
            case .focus:
                choices(.focus, title: "Where should we start?", subtitle: "You can do everything later.",
                        options: focusOptions, selected: focus?.rawValue) { key in
                    focus = TrainingProfile.Focus(rawValue: key); page = .equipment
                }
            case .equipment: equipmentPage
            case .questions: questions
            case .advice: advice
            case .camera: camera
            case .phoneSetup:
                if let squat = library?["squat"] {
                    PhoneSetupView(spec: squat, progress: progress(.phoneSetup)) { page = .voice }
                }
            case .voice: voicePrimer
            case .plan: planReveal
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
            primaryButton("Get started", id: "getStarted") { page = .name }
            Text("Dominion coaches technique for fitness. It isn't medical advice.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }

    // MARK: - Steps (one layout: OnboardingStep)

    /// Position in onboarding, for the progress bar.
    private func progress(_ page: Page) -> Double {
        let order: [Page] = [.name, .goal, .level, .days, .focus, .equipment, .questions, .camera, .phoneSetup, .voice, .plan]
        let i = order.firstIndex(of: page == .advice ? .questions : page) ?? 0
        return Double(i + 1) / OnboardingStep<EmptyView>.totalSteps
    }

    private func back(from page: Page) -> (() -> Void)? {
        let previous: [Page: Page] = [.name: .welcome, .goal: .name, .level: .goal, .days: .level, .focus: .days,
                                      .equipment: .focus, .voice: .phoneSetup, .plan: .voice, .advice: .questions]
        guard firstRun, let p = previous[page] else { return nil }
        return { self.page = p }
    }

    /// One-tap choice page: picking a card moves on.
    private func choices(_ page: Page, title: String, subtitle: String, options: [(key: String, symbol: String, title: String, detail: String?)],
                         selected: String?, pick: @escaping (String) -> Void) -> some View {
        OnboardingStep(progress: progress(page), onBack: back(from: page), title: title, subtitle: subtitle,
                       primaryTitle: "Continue", primaryID: "choiceContinue-\(page)", primaryEnabled: selected != nil,
                       primary: { if let selected { pick(selected) } }) {
            VStack(spacing: 12) {
                ForEach(options, id: \.key) { option in
                    Button {
                        Feedback.shared.play(.selection, soundOn: false)
                        pick(option.key)
                    } label: {
                        ChoiceCard(symbol: option.symbol, title: option.title, detail: option.detail,
                                   selected: selected == option.key)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected == option.key ? .isSelected : [])
                    .accessibilityIdentifier("choice-\(option.key)")
                }
            }
        }
    }

    private var goalOptions: [(key: String, symbol: String, title: String, detail: String?)] {
        [("strength", "figure.strengthtraining.traditional", "Build strength", "Squats, push-ups, lunges"),
         ("mobility", "figure.flexibility", "Move better", "Range and control"),
         ("both", "figure.mixed.cardio", "Both", "A bit of each")]
    }
    private var levelOptions: [(key: String, symbol: String, title: String, detail: String?)] {
        [("new", "1.circle", "New to this", "We'll start with 6 reps"),
         ("regular", "2.circle", "I train sometimes", "We'll start with 8 reps"),
         ("advanced", "3.circle", "I train a lot", "We'll start with 12 reps")]
    }
    private var dayOptions: [(key: String, symbol: String, title: String, detail: String?)] {
        TrainingProfile.dayChoices.map { ("\($0)", "calendar", "\($0) days a week", $0 == 3 ? "A good place to start" : nil) }
    }
    private var focusOptions: [(key: String, symbol: String, title: String, detail: String?)] {
        [("lower", "figure.step.training", "Legs and hips", nil), ("upper", "figure.arms.open", "Arms and chest", nil),
         ("core", "figure.core.training", "Core", nil), ("fullBody", "figure.walk", "Full body", nil)]
    }

    // MARK: - Name (optional, first name only)

    private var namePage: some View {
        OnboardingStep(progress: progress(.name), onBack: back(from: .name), title: "What should I call you?",
                       subtitle: "Optional. I'll use it when you do something worth cheering.",
                       primaryTitle: "Continue", primaryID: "nameContinue",
                       primaryEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                       primary: { page = .goal },
                       skipTitle: "Skip", skipID: "nameSkip", skip: { name = ""; page = .goal }) {
            TextField("First name", text: $name)
                .font(Theme.body.weight(.semibold))
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .focused($nameFocused)
                .onSubmit { page = .goal }
                .padding(.horizontal, Theme.padding)
                .frame(minHeight: 72)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
                .accessibilityIdentifier("nameField")
        }
    }

    // MARK: - Equipment

    private var equipmentPage: some View {
        OnboardingStep(progress: progress(.equipment), onBack: back(from: .equipment), title: "What do you have?",
                       subtitle: "Pick any. Every first-week exercise needs only you.",
                       primaryTitle: "Continue", primaryID: "equipmentContinue",
                       primary: {
                           if let goal, let level, let days, let focus {
                               AppData.profile = TrainingProfile(goal: goal, level: level, daysPerWeek: days, focus: focus,
                                                                 name: name, equipment: equipment)
                           }
                           page = .questions
                       }) {
            VStack(spacing: 12) {
                ForEach([(Equipment.pullUpBar, "figure.climbing", "Pull-up bar"),
                         (.dipBars, "figure.strengthtraining.functional", "Dip bars"),
                         (.mat, "rectangle.portrait", "Exercise mat")], id: \.0) { item, symbol, label in
                    let on = equipment.contains(item)
                    Button {
                        Feedback.shared.play(.selection, soundOn: false)
                        if on { equipment.remove(item) } else { equipment.insert(item) }
                    } label: {
                        ChoiceCard(symbol: symbol, title: label, detail: nil, selected: on)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("equip-\(item.rawValue)")
                }
            }
        }
    }

    // MARK: - Voice primer (optional)

    private var voicePrimer: some View {
        OnboardingStep(progress: progress(.voice), onBack: back(from: .voice), title: "Coach me hands-free?",
                       subtitle: "Recognised on your iPhone. Audio never leaves it.",
                       primaryTitle: "Turn on voice commands", primaryID: "voiceOn", primary: { enableVoice() },
                       skipTitle: "Not now", skipID: "voiceNotNow", skip: { page = .plan }) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach([("\"Done\"", "ends a set"), ("\"Next set\"", "starts the next one"),
                         ("\"Show me\"", "replays the clean rep"), ("\"Twelve reps\"", "sets your target")], id: \.0) { say, does in
                    HStack(alignment: .firstTextBaseline) {
                        Text(say).font(Theme.body.weight(.semibold))
                        Text(does).font(Theme.body).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// Asks for speech and microphone only because they chose to turn it on.
    /// On only if both are allowed; a refusal leaves it off (Settings can turn it on later).
    private func enableVoice() {
        #if DEBUG
        if DemoMode.isActive { AppData.voiceCommands = true; page = .plan; return }
        #endif
        SFSpeechRecognizer.requestAuthorization { speech in
            AVAudioApplication.requestRecordPermission { mic in
                DispatchQueue.main.async {
                    AppData.voiceCommands = speech == .authorized && mic
                    page = .plan
                }
            }
        }
    }

    // MARK: - Plan reveal

    private var firstPlans: [SessionPlan] {
        guard let library, let profile = AppData.profile else { return [] }
        return FirstSession.plans(for: profile, library: library)
    }

    private var planReveal: some View {
        OnboardingStep(progress: progress(.plan), onBack: back(from: .plan),
                       title: "\(firstPlans.count) exercises, about \(FirstSession.estimatedMinutes(firstPlans)) minutes",
                       subtitle: "Your first session. Before each one I'll show you a clean rep.",
                       primaryTitle: "Let's go", primaryID: "planStart", primary: { if let record { onDone(record) } }) {
            VStack(spacing: 0) {
                ForEach(firstPlans, id: \.exerciseID) { plan in
                    HStack {
                        Text(library?[plan.exerciseID]?.name ?? plan.exerciseID).font(Theme.body.weight(.semibold))
                        Spacer()
                        Text(plan.label).font(Theme.body).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 56)
                    .padding(.horizontal, Theme.padding)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("planSummary")
        }
    }

    // MARK: - Safety

    private var questions: some View {
        OnboardingStep(progress: progress(.questions), onBack: nil, title: "Before you train",
                       subtitle: "Seven quick questions. Your answers stay on this phone.",
                       primaryTitle: "Continue", primaryID: "continueButton", primaryEnabled: allAnswered,
                       primary: { finishQuestions() }) {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(SafetyGuard.screeningQuestions) { q in
                        QuestionRow(id: q.id, text: q.text, answer: binding(for: q.id))
                    }
                }
                .padding(.bottom, 12)
            }
        }
    }

    private var advice: some View {
        OnboardingStep(progress: progress(.advice), onBack: nil, title: "Check in with a professional first",
                       subtitle: "If anything hurts during a set, stop. After every set I'll ask how it felt.",
                       primaryTitle: "I understand, continue", primaryID: "acknowledgeAdvice",
                       primary: { finish(ScreeningRecord(answers: answers, acknowledgedAdvice: true)) },
                       skipTitle: "Change my answers", skipID: "changeAnswers", skip: { page = .questions }) {
            Label(SafetyGuard.screeningAdvice, systemImage: "heart.text.square.fill")
                .font(Theme.body)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Camera primer (before the system prompt)

    private var camera: some View {
        OnboardingStep(progress: progress(.camera), onBack: nil, title: "I watch through the camera",
                       subtitle: "Video never leaves your phone. Only numbers are saved.",
                       primaryTitle: "Allow camera", primaryID: "allowCamera", primary: { requestCamera() }) {
            VStack(alignment: .leading, spacing: 16) {
                primerStep(1, "iphone.gen3", "Prop your phone at hip height, screen facing you.")
                primerStep(2, "figure.walk", "Step back about 2.5 m.")
                primerStep(3, "figure.stand", "Stand side-on so I can see your whole body.")
            }
        }
    }

    private func primerStep(_ n: Int, _ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(.white).frame(width: 28)
            Text(text).font(Theme.body).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Asks only now, after showing why. Whatever the answer, carry on: a refusal shows its own way
    /// back (Open Settings) on the workout screen.
    private func requestCamera() {
        #if DEBUG
        if DemoMode.isActive {
            page = .phoneSetup
            return
        }
        #endif
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { _ in
                DispatchQueue.main.async { page = .phoneSetup }
            }
        } else {
            page = .phoneSetup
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

    /// First run continues: camera primer (if not yet allowed), phone setup, voice primer, plan reveal.
    /// Updating answers later is done here.
    private func finish(_ record: ScreeningRecord) {
        guard firstRun else {
            onDone(record)
            return
        }
        self.record = record
        page = AVCaptureDevice.authorizationStatus(for: .video) == .authorized ? .phoneSetup : .camera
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
