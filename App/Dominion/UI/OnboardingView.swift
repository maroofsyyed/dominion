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
                    focus = TrainingProfile.Focus(rawValue: key)
                    page = .equipment
                }
            case .equipment: equipmentPage
            case .questions: questions
            case .advice: advice
            case .camera: camera
            case .phoneSetup:
                if let squat = library?["squat"] {
                    PhoneSetupView(spec: squat) { page = .voice }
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
        case .name: return .welcome
        case .goal: return .name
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

    // MARK: - Name (optional, first name only)

    private var namePage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("What should I call you?").font(Theme.display(32)).fixedSize(horizontal: false, vertical: true)
            Text("Optional. I'll use it when you do something worth cheering. It stays on this phone.")
                .font(Theme.body).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
            TextField("First name", text: $name)
                .font(Theme.title)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .focused($nameFocused)
                .onSubmit { page = .goal }
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
                .accessibilityIdentifier("nameField")
            Spacer()
            primaryButton(name.trimmingCharacters(in: .whitespaces).isEmpty ? "Skip" : "Continue", id: "nameContinue") {
                page = .goal
            }
        }
        .padding(24)
        .onAppear { nameFocused = true }
    }

    // MARK: - Equipment

    private var equipmentPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What do you have?").font(Theme.display(32))
            Text("Pick any. Nothing is fine: every first-week exercise needs only you.")
                .font(Theme.body).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
            ForEach([(Equipment.pullUpBar, "Pull-up bar", "figure.climbing"), (.dipBars, "Dip bars", "figure.strengthtraining.functional"),
                     (.mat, "Exercise mat", "rectangle.portrait")], id: \.0) { item, label, symbol in
                let on = equipment.contains(item)
                Button {
                    Feedback.shared.play(.selection, soundOn: false)
                    if on { equipment.remove(item) } else { equipment.insert(item) }
                } label: {
                    HStack {
                        Image(systemName: symbol).frame(width: 28)
                        Text(label).font(Theme.title)
                        Spacer()
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(on ? Theme.accent : Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .padding(.horizontal, 18)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("equip-\(item.rawValue)")
            }
            Spacer()
            primaryButton(equipment.isEmpty ? "I have none of these" : "Continue", id: "equipmentContinue") {
                if let goal, let level, let days, let focus {
                    AppData.profile = TrainingProfile(goal: goal, level: level, daysPerWeek: days, focus: focus,
                                                      name: name, equipment: equipment)
                }
                page = .questions
            }
        }
        .padding(24)
    }

    // MARK: - Voice primer (optional)

    private var voicePrimer: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Image(systemName: "waveform").font(.system(size: 44)).foregroundStyle(Theme.accent)
            Text("Coach me hands-free?").font(Theme.display(30))
            VStack(alignment: .leading, spacing: 10) {
                Text("Say \"done\" to end a set, \"next set\" to go on, \"show me\" to see the form, or a number like \"twelve reps\".")
                    .font(Theme.body).fixedSize(horizontal: false, vertical: true)
                Label("Recognised on your iPhone. Audio never leaves it.", systemImage: "lock.fill")
                    .font(Theme.caption).foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            primaryButton("Turn on voice commands", id: "voiceOn") { enableVoice() }
            Button("Not now") { page = .plan }
                .font(Theme.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("voiceNotNow")
        }
        .padding(24)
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
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Your first session").font(Theme.caption.weight(.semibold)).foregroundStyle(Theme.accent).textCase(.uppercase)
            Text("\(firstPlans.count) exercises, about \(FirstSession.estimatedMinutes(firstPlans)) minutes")
                .font(Theme.display(30)).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("planSummary")
            VStack(alignment: .leading, spacing: 12) {
                ForEach(firstPlans, id: \.exerciseID) { plan in
                    HStack {
                        Text(library?[plan.exerciseID]?.name ?? plan.exerciseID).font(Theme.title)
                        Spacer()
                        Text(plan.label).font(Theme.body).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(18)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
            Text("Before each one I'll show you a clean rep.").font(Theme.body).foregroundStyle(Theme.textSecondary)
            Spacer()
            primaryButton("Let's go", id: "planStart") { if let record { onDone(record) } }
        }
        .padding(24)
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
