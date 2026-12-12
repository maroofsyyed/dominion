import FormEngine
import SwiftUI

/// Home. One idea: what to do today, and one Start button. The streak of training days sits above it;
/// every exercise and its progress is one tap away, not the first thing you see.
struct TodayView: View {
    let library: ExerciseLibrary
    /// After "Delete all my data" in Settings: back to day one.
    var onReset: () -> Void = {}
    @State private var showingSettings = false
    /// The guided session: Start runs today's exercises in order with rest between them.
    @State private var sessionActive = false
    @State private var startedWithHistory = true
    @State private var upNext: ExerciseSpec?
    @State private var reveal: SessionReveal?
    /// The exercise that was last open (the cover's onDismiss runs after `running` is cleared).
    @State private var lastRun: String?
    /// "Start now" on Up next: opened after Up next has finished dismissing, so the two covers never collide.
    @State private var pendingStart: ExerciseSpec?
    @Environment(\.scenePhase) private var scenePhase
    @State private var todays: [SessionPlan] = []
    @State private var doneToday: Set<String> = []
    @State private var streak = 0
    @State private var hasHistory = false
    @State private var lastHighlight: String?
    @State private var running: ExerciseSpec?
    @State private var showingAll = false
    @State private var historySpec: ExerciseSpec?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var profile: TrainingProfile? { AppData.profile }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                streakChip
                planCard
                Button { showingAll = true } label: {
                    Label("All exercises", systemImage: "list.bullet")
                        .font(Theme.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("allExercises")
                if let lastHighlight {
                    Label(lastHighlight, systemImage: "chart.line.uptrend.xyaxis")
                        .font(Theme.body)
                        .foregroundStyle(Theme.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("lastHighlight")
                }
            }
            .padding(Theme.padding)
        }
        .background(Theme.background)
        // A container: its own element, so the controls inside keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("todayView")
        .fullScreenCover(item: $running, onDismiss: workoutClosed) { spec in
            WorkoutView(spec: spec, plan: plan(for: spec))
        }
        .fullScreenCover(item: $upNext, onDismiss: {
            if let spec = pendingStart {
                pendingStart = nil
                running = spec
            }
        }) { spec in
            UpNextView(spec: spec, plan: plan(for: spec), ghost: GhostReference.bundled(spec.id),
                       onStart: { pendingStart = spec; upNext = nil },
                       onStop: { upNext = nil; sessionActive = false })
        }
        // A new day while the app sat in the background: refresh ticks, streak and the Start button.
        .onChange(of: scenePhase) { _, phase in if phase == .active { load() } }
        .sheet(item: $reveal) { RevealView(reveal: $0) }
        .onChange(of: running?.id) { _, id in if let id { lastRun = id } }
        .sheet(isPresented: $showingAll, onDismiss: load) { ExercisePickerView(library: library) }
        .sheet(item: $historySpec) { HistoryView(spec: $0) }
        .sheet(isPresented: $showingSettings, onDismiss: load) { SettingsView(onDeletedAll: onReset) }
        .task {
            load()
            #if DEBUG
            openDemoTarget()
            #endif
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Today").font(Theme.display(40))
                Spacer()
                Button { showingSettings = true } label: {
                    Image(systemName: "gearshape").font(.title3.weight(.semibold)).foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("openSettingsScreen")
            }
            if let profile {
                Text(profile.summary).font(Theme.body).foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.top, 12)
    }

    private var streakChip: some View {
        HStack(spacing: 10) {
            Image(systemName: "flame.fill").foregroundStyle(streak > 0 ? Theme.accent : Theme.textSecondary)
            Text(streak > 0 ? "\(streak) training \(streak == 1 ? "day" : "days") in a row"
                            : "Start your streak today")
                .font(Theme.body.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.surface, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trainingStreak")
    }

    private var next: SessionPlan? { todays.first { !doneToday.contains($0.exerciseID) } }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(hasHistory ? "Today's session" : "Your first session")
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .textCase(.uppercase)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(todays, id: \.exerciseID) { plan in
                    HStack {
                        Image(systemName: doneToday.contains(plan.exerciseID) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(doneToday.contains(plan.exerciseID) ? Theme.accent : Theme.textSecondary)
                        Text(library[plan.exerciseID]?.name ?? plan.exerciseID).font(Theme.body.weight(.semibold))
                        Spacer()
                        Text(plan.label).font(Theme.body).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let next, let spec = library[next.exerciseID] {
                Button {
                    sessionActive = true
                    startedWithHistory = hasHistory && !isFirstSessionDay
                    running = spec
                } label: {
                    Text("Start \(spec.name.lowercased())")
                        .font(Theme.title)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(Theme.accent, in: Capsule())
                }
                .accessibilityIdentifier("startToday")
            } else if !todays.isEmpty {
                Label("Done for today. Nice work.", systemImage: "checkmark.seal.fill")
                    .font(Theme.title)
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("doneToday")
            }
        }
        .padding(20)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
    }

    // MARK: - Guided session

    /// True when every set so far is from today: today is the first session.
    private var isFirstSessionDay: Bool {
        let all = library.exercises.flatMap { AppData.history.records(for: $0.id) }
        return !all.isEmpty && all.allSatisfy { Calendar.current.isDateInToday($0.date) }
    }

    /// After a workout closes: on to the next exercise (with rest), or the reveal after the first session.
    private func workoutClosed() {
        let finished = lastRun
        load()
        guard sessionActive else { return }
        // Closed before doing a set: the session stops here.
        guard let finished, doneToday.contains(finished) else {
            sessionActive = false
            return
        }
        if let next, let spec = library[next.exerciseID] {
            upNext = spec
        } else {
            sessionActive = false
            if !startedWithHistory { showReveal() }
        }
    }

    private func showReveal() {
        let today = library.exercises.flatMap { AppData.history.records(for: $0.id) }
            .filter { Calendar.current.isDateInToday($0.date) }
        reveal = SessionReveal.make(from: today, library: library)
    }

    // MARK: - Data (small file reads when Today appears, never per frame)

    private func load() {
        let profile = self.profile ?? TrainingProfile(goal: .strength, level: .regular, daysPerWeek: 3, focus: .fullBody)
        let all = library.exercises.flatMap { AppData.history.records(for: $0.id) }
        hasHistory = !all.isEmpty
        streak = TrainingStreak.current(trainingDays: all.map(\.date), daysPerWeek: profile.daysPerWeek)
        let calendar = Calendar.current
        todays = FirstSession.exerciseIDs(for: profile).compactMap { id in
            guard let spec = library[id] else { return nil }
            return plan(for: spec)
        }
        // Done means every planned set of it today, not just one.
        let setsToday = Dictionary(grouping: all.filter { calendar.isDateInToday($0.date) }, by: \.exerciseID).mapValues(\.count)
        doneToday = Set(todays.filter { (setsToday[$0.exerciseID] ?? 0) >= $0.sets }.map(\.exerciseID))
        // The most recently trained exercise's trend across sessions ("8° more range over 10 sessions").
        if let last = all.max(by: { $0.date < $1.date }), let spec = library[last.exerciseID] {
            let points = SessionHistory.sessions(AppData.history.records(for: spec.id), exercise: spec)
            lastHighlight = SessionHistory.headline(points, exercise: spec).map { "\(spec.name): \($0)" }
        } else {
            lastHighlight = nil
        }
    }

    /// The first session runs 2 sets each; after that, Progression plans from history.
    private func plan(for spec: ExerciseSpec) -> SessionPlan {
        AppData.plan(for: spec, library: library)
    }

    #if DEBUG
    /// Demo mode: open the requested workout, or its progress screen for `-demoStage history`.
    private func openDemoTarget() {
        guard DemoMode.isActive else { return }
        if DemoMode.stage == .history {
            historySpec = library[DemoMode.workoutID ?? "squat"]
        } else if DemoMode.stage == .upnext {
            sessionActive = true
            upNext = library[todays.dropFirst().first?.exerciseID ?? "push-up"]
        } else if DemoMode.stage == .reveal {
            showReveal()
        } else if let id = DemoMode.workoutID, let spec = library[id] {
            running = spec
        }
    }
    #endif
}
