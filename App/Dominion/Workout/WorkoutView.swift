import FormEngine
import SwiftUI

struct WorkoutView: View {
    @State private var model: WorkoutModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(spec: ExerciseSpec, plan: SessionPlan) {
        _model = State(initialValue: WorkoutModel(spec: spec, plan: plan))
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch model.stage {
            case .starting:
                ProgressView().tint(Theme.accent)
            case .denied:
                ContentUnavailableView {
                    Label("Camera access needed", systemImage: "camera")
                } description: {
                    Text("Dominion needs the camera to see your form. Video never leaves your iPhone.")
                } actions: {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .accessibilityIdentifier("openSettings")
                }
            case .failed:
                ContentUnavailableView {
                    Label("The camera didn't start", systemImage: "camera.badge.ellipsis")
                } description: {
                    Text("Another app may be using it. Close other camera apps, then try again.")
                } actions: {
                    Button("Try again") { Task { await model.retry() } }
                        .accessibilityIdentifier("retryCamera")
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                }
            case .setup, .live, .review:
                live
            }
        }
        .overlay(alignment: .topLeading) { topBar }
        .sheet(isPresented: Binding(get: { model.stage == .review }, set: { _ in })) {
            ReviewSheet(model: model, onNext: model.nextSet, onDone: close)
                .presentationDetents([.medium, .large])
                .interactiveDismissDisabled()
        }
        .task { await model.start() }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            model.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private var live: some View {
        ZStack {
            cameraLayer.ignoresSafeArea()
            // Its own view, so 30 fps pose updates redraw only the skeleton, not this screen.
            LiveSkeleton(model: model).ignoresSafeArea()
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            VStack {
                Spacer()
                if model.stage == .setup {
                    SetupCard(model: model)
                        .transition(.opacity)
                        // A container: its own element, so the controls inside keep their own identifiers.
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("setupCard")
                } else {
                    if let cue = model.cue {
                        CueBanner(cue: cue)
                            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    } else if model.isTrackingLost {
                        CueBanner(text: CuePolicy.trackingLostLine, color: Theme.textSecondary,
                                  symbol: "figure.stand")
                    } else if let line = model.scriptInstruction {
                        CueBanner(text: line, color: Theme.color(for: .critical), symbol: "record.circle")
                    }
                    bottomPanel
                }
            }
            .padding(Theme.padding)
            .animation(.spring(duration: 0.3), value: model.cue)
            .animation(.easeInOut(duration: 0.25), value: model.stage)
            ghostLayer
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: model.ghostShowing)
    }

    // MARK: - Ghost coach

    /// A small lime dot before each thing to watch.
    private struct WatchPointStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                configuration.icon.font(.system(size: 8)).foregroundStyle(Theme.accent)
                configuration.title
            }
        }
    }

    /// The intro closes after one rep; demo's `-demoGhost hold` keeps it up, as stills, for a screenshot
    /// (an endless animation never lets the UI test's accessibility audit settle).
    private var introFinish: (() -> Void)? {
        #if DEBUG
        if DemoMode.ghostHold { return nil }
        #endif
        return model.hideGhost
    }

    @ViewBuilder private var ghostLayer: some View {
        if let ghost = model.ghost, let mode = model.ghostShowing {
            switch mode {
            case .fullScreen:
                ZStack {
                    Theme.ghostBackdrop.ignoresSafeArea()
                    VStack(spacing: 16) {
                        Spacer(minLength: 120)   // clear of the controls row
                        Text("Watch one clean rep").font(Theme.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent).textCase(.uppercase)
                        GhostCoachView(reference: ghost, spec: model.spec, onFinish: introFinish, stillsOnly: introFinish == nil)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if let watch = model.spec.watchPoints, !watch.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(watch, id: \.self) { point in
                                    Label(point, systemImage: "circle.fill")
                                        .labelStyle(WatchPointStyle())
                                        .font(Theme.body.weight(.semibold))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Watch for: " + watch.joined(separator: ", "))
                            .accessibilityIdentifier("ghostWatch")
                        }
                        Button(action: model.hideGhost) {
                            Text("Got it").font(Theme.body.weight(.semibold)).foregroundStyle(Theme.onAccent)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Theme.accent, in: Capsule())
                        }
                        .accessibilityIdentifier("ghostGotIt")
                        .padding(.bottom, 16)
                    }
                    .padding(.horizontal, Theme.padding)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ghostIntro")
                .transition(.opacity)
            case .inset:
                // 60 % of the width, top centre: the camera and the counter stay visible; closes on the next rep.
                GeometryReader { geo in
                    // One pass of the clean rep, or until the next rep (holds have none), then it closes.
                    GhostCoachView(reference: ghost, spec: model.spec, onFinish: model.hideGhost)
                        .frame(width: geo.size.width * 0.6, height: geo.size.width * 0.6 * 1.2)
                        .background(Theme.ghostBackdrop, in: RoundedRectangle(cornerRadius: Theme.corner))
                        .overlay(RoundedRectangle(cornerRadius: Theme.corner).stroke(Theme.accent.opacity(0.5), lineWidth: 1))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 140)
                }
                .onTapGesture(perform: model.hideGhost)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ghostInset")
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder private var cameraLayer: some View {
        if let session = model.pipeline.captureSession {
            CameraPreview(session: session)
        } else {
            #if DEBUG
            DemoBackdrop()
            #else
            Theme.background
            #endif
        }
    }

    private var bottomPanel: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                if model.spec.mode == .reps, model.cleanStreak >= 2 {
                    StreakFlame(count: model.cleanStreak)
                }
                Text(model.spec.mode == .reps ? model.counterText : timeString(displayedHold))
                    .font(Theme.display(88))
                    .monospacedDigit()
                    .foregroundStyle(model.isBonus ? Theme.bonus : .white)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .snappy, value: model.counterText)
                    .accessibilityIdentifier("liveCounter")
                    .accessibilityLabel(model.spec.mode == .reps ? counterLabel : "\(displayedHold) seconds")
                Text(model.spec.mode == .reps ? repsLabel : holdLabel)
                    .font(Theme.title)
                    .foregroundStyle(model.isBonus ? Theme.bonus : Theme.textSecondary)
            }
            Spacer()
            Button(action: model.endSet) {
                Text("End set")
                    .font(Theme.body.weight(.semibold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(Theme.accent, in: Capsule())
            }
            .accessibilityIdentifier("endSet")
        }
        .accessibilityElement(children: .contain)
    }

    /// "of 10" before the target, "bonus" after it.
    private var repsLabel: String {
        guard model.hasTarget else { return "reps" }
        return model.isBonus ? "bonus" : "of \(model.targetReps)"
    }

    private var counterLabel: String {
        guard model.hasTarget else { return "\(model.counterText) reps" }
        return model.isBonus ? "Target hit, \(model.counterText) bonus" : "\(model.counterText) of \(model.targetReps) reps"
    }

    /// While not holding, show the last hold rather than a bare 0.
    private var displayedHold: Int {
        model.holdSeconds > 0 ? model.holdSeconds : (model.lastHoldSeconds ?? 0)
    }

    private var holdLabel: String {
        if model.holdSeconds == 0, model.lastHoldSeconds != nil { return "last hold, s" }
        if let target = model.spec.hold?.targetSeconds { return "of \(Int(target)) s" }
        return "seconds"
    }

    /// Controls on one row, so the exercise name below gets the full width and never hyphenates.
    private var topBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(Theme.scrim, in: Circle())
                }
                .accessibilityLabel("Close workout")
                .accessibilityIdentifier("closeWorkout")
                Spacer()
                HStack(spacing: 8) {
                    if model.stage == .setup || model.isRecording {
                        toggle("record.circle", id: "recordToggle", label: "Record this set for testing", isOn: model.isRecording,
                               tint: model.isRecording ? Theme.color(for: .critical) : nil) {
                            model.isRecording.toggle()
                        }
                        // Locked once the set starts: the script is already running.
                        .disabled(model.stage != .setup)
                        .accessibilityHint(model.stage == .setup ? "" : "Recording. Change it before the next set.")
                    }
                    if model.ghost != nil, model.stage == .setup || model.stage == .live {
                        toggle("figure.strengthtraining.traditional", id: "showForm", label: "Show me one clean rep",
                               isOn: model.ghostShowing != nil, tint: model.ghostShowing != nil ? Theme.accent : nil) {
                            model.ghostShowing == nil ? model.showGhost() : model.hideGhost()
                        }
                    }
                    toggle(model.isVoiceOn ? "mic.fill" : "mic.slash", id: "voiceToggle", label: "Voice commands", isOn: model.isVoiceOn,
                           tint: model.isVoiceOn ? Theme.accent : nil) { model.toggleVoice() }
                    toggle(model.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", id: "muteToggle",
                           label: "Voice coaching", isOn: !model.isMuted) { model.isMuted.toggle() }
                    toggle("gauge.with.needle", id: "hudToggle", label: "Latency display", isOn: model.showsHUD) { model.showsHUD.toggle() }
                }
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.spec.name).font(Theme.body.weight(.semibold))
                    Text(model.planLine).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    if let notice = model.voiceNotice {
                        Text(notice).font(Theme.caption).foregroundStyle(Theme.color(for: .warning))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 220, alignment: .leading)
                    }
                }
                // Same solid scrim as the buttons and cues: readable over any camera background.
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Theme.scrim, in: RoundedRectangle(cornerRadius: 14))
                Spacer(minLength: 12)
                if model.showsHUD { LatencyHUD(snapshot: model.latency) }
            }
        }
        .foregroundStyle(.white)
        .padding(Theme.padding)
    }

    private func toggle(_ symbol: String, id: String, label: String, isOn: Bool, tint: Color? = nil,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(tint ?? .white)
                .frame(width: 44, height: 44)
                .background(Theme.scrim, in: Circle())
        }
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityIdentifier(id)
    }

    private func close() {
        model.stop()
        dismiss()
    }

    private func timeString(_ total: Int) -> String {
        return total >= 60 ? String(format: "%d:%02d", total / 60, total % 60) : "\(total)"
    }
}

private struct CueBanner: View {
    let text: String
    let color: Color
    let symbol: String

    init(cue: Cue) {
        text = cue.text
        color = cue.kind == .praise || cue.kind == .holdTarget ? Theme.accent : Theme.color(for: cue.severity)
        symbol = cue.kind == .praise || cue.kind == .holdTarget ? "hand.thumbsup.fill" : "exclamationmark.circle.fill"
    }

    init(text: String, color: Color, symbol: String) {
        self.text = text
        self.color = color
        self.symbol = symbol
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color)
            Text(text).font(Theme.cue).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.scrim, in: RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).stroke(color.opacity(0.8), lineWidth: 2))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("cueBanner")
    }
}

private struct SetupCard: View {
    let model: WorkoutModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if model.setupInstruction == nil {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                    Text("Hold still…").font(Theme.body.weight(.semibold))
                } else {
                    ProgressView().tint(Theme.accent)
                    Text("Checking your setup").font(Theme.body.weight(.semibold))
                }
            }
            Text(model.setupInstruction ?? model.spec.setup)
                .font(Theme.setupLine)
                .fixedSize(horizontal: false, vertical: true)
            if model.setupInstruction != nil {
                Text(model.spec.setup).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            }
            if model.spec.mode == .reps {
                TargetStepper(model: model)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Theme.scrim, in: RoundedRectangle(cornerRadius: Theme.corner))
    }
}

/// The rep target for the next set: pre-filled from Progression, −/+ here, or "twelve reps" by voice.
struct TargetStepper: View {
    let model: WorkoutModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Target").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                Text("\(model.targetReps) reps")
                    .font(Theme.display(28))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: model.targetReps)
            }
            Spacer()
            step("minus", label: "One rep fewer", delta: -1)
                .disabled(model.targetReps <= SetFlow.targetRange.lowerBound)
            step("plus", label: "One rep more", delta: 1)
                .disabled(model.targetReps >= SetFlow.targetRange.upperBound)
        }
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("targetStepper")
    }

    private func step(_ symbol: String, label: String, delta: Int) -> some View {
        Button { model.adjustTarget(by: delta) } label: {
            Image(systemName: symbol)
                .font(.title3.weight(.bold))
                .frame(width: 52, height: 52)
                .background(Theme.surfaceRaised, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue("\(model.targetReps) reps")
        .accessibilityIdentifier(delta < 0 ? "targetMinus" : "targetPlus")
    }
}

/// Consecutive clean reps. Resets on a fault; bonus reps only count when they're clean.
private struct StreakFlame: View {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill").foregroundStyle(Theme.accent)
                .symbolEffect(.bounce, value: reduceMotion ? 0 : count)
            Text("\(count) clean in a row")
                .font(Theme.body.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.scrim, in: Capsule())
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cleanStreak")
    }
}

private struct ReviewSheet: View {
    let model: WorkoutModel
    let onNext: () -> Void
    let onDone: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Set \(model.setNumber) done").font(Theme.title)
                // Resting is what matters now: the countdown sits on top, never below the fold.
                if let left = model.restRemaining {
                    RestCountdown(seconds: left, onAdd: { model.addRest(15) })
                }
                // While resting, the next set's target can still change (−/+ or "twelve reps").
                if model.spec.mode == .reps, model.painAction != nil, model.canContinue, !model.planComplete {
                    TargetStepper(model: model)
                }
                // After a pain answer the stop message below is the only guidance: never invite another set.
                if model.canContinue {
                    Text(model.planComplete ? "That's all \(model.plan.sets) planned sets. Finish, or do another."
                                            : "\(model.planLine). \(model.plan.reason)")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // One row when the labels fit, two columns when they don't: labels are never cut.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { ForEach(stats, id: \.label) { stat($0) } }
                    Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                        ForEach(Array(stride(from: 0, to: stats.count, by: 2)), id: \.self) { i in
                            GridRow {
                                stat(stats[i])
                                if i + 1 < stats.count { stat(stats[i + 1]) } else { Color.clear }
                            }
                        }
                    }
                }
                if let headline = model.progress.headline {
                    Label(headline, systemImage: "chart.line.uptrend.xyaxis")
                        .font(Theme.body.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let review = model.review {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: review.source == .model ? "sparkles" : "text.bubble")
                            .foregroundStyle(Theme.accent)
                        Text(review.text).font(Theme.body).foregroundStyle(.white.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let status = model.recordingStatus {
                    Label(status, systemImage: "record.circle")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                painAdvice
            }
            .padding(24)
        }
        // One action at a time, always in reach: first "How did that feel?", then Finish / Next set.
        .safeAreaInset(edge: .bottom) {
            Group {
                if model.painAction == nil { painCheckIn } else { buttons }
            }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(Theme.surface)
        }
        // A container: its own element, so the controls inside keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reviewSheet")
        .presentationBackground(Theme.surface)
    }

    private var painCheckIn: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("How did that feel?", systemImage: "hand.raised.fill")
                .font(Theme.body.weight(.semibold))
            // A safety answer must always read in full: one row when it fits, stacked when it doesn't.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(spacing: 8) { chips }
            }
        }
    }

    @ViewBuilder private var chips: some View {
        chip("Good", id: "painGood") { model.checkIn(.fine) }
        chip("Some discomfort", id: "painDiscomfort") { model.checkIn(.discomfort) }
        chip("Pain", id: "painPain") { model.checkIn(.pain) }
    }

    @ViewBuilder private var painAdvice: some View {
        switch model.painAction {
        case nil, .carryOn?:
            EmptyView()
        case let .easeOff(message)?, let .stop(message)?:
            Label(message, systemImage: "heart.text.square")
                .font(Theme.body)
                .foregroundStyle(Theme.color(for: .warning))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var buttons: some View {
        HStack {
            Button("Finish", action: onDone)
                .accessibilityIdentifier("finishWorkout")
                .font(Theme.body.weight(.semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Theme.surfaceRaised, in: Capsule())
            if model.canContinue {
                Button(action: onNext) {
                    Text("Next set").foregroundStyle(Theme.onAccent)
                        .font(Theme.body.weight(.semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Theme.accent, in: Capsule())
                }
                .accessibilityIdentifier("nextSet")
            }
        }
    }

    private func chip(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.body.weight(.semibold))
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surfaceRaised, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private struct Stat {
        let value: String
        let label: String
        var color: Color = .white
    }

    private var stats: [Stat] {
        let s = model.summary
        guard model.spec.mode == .reps else {
            return [Stat(value: "\(Int(s.holdSeconds.rounded()))", label: "seconds"),
                    Stat(value: "\(s.faultCounts.reduce(0) { $0 + $1.count })", label: "corrections")]
        }
        var out = [Stat(value: "\(s.reps.count)", label: "reps"), Stat(value: "\(s.cleanReps)", label: "clean"),
                   Stat(value: "\(s.bestCleanStreak)", label: "best clean streak")]
        if s.bonusReps > 0 {
            out.append(Stat(value: "+\(s.bonusReps)", label: "bonus", color: Theme.bonus))
        } else if s.partialReps > 0 {
            out.append(Stat(value: "\(s.partialReps)", label: "partial"))
        }
        return out
    }

    private func stat(_ stat: Stat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(stat.value).font(Theme.display(34)).monospacedDigit().foregroundStyle(stat.color)
                .fixedSize()
            Text(stat.label).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Rest between sets. Big enough to read from where you train; the next set starts by itself.
private struct RestCountdown: View {
    let seconds: Int
    let onAdd: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Rest").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                    .font(Theme.display(56))
                    .accessibilityLabel("\(seconds) seconds of rest left")
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(reduceMotion ? nil : .snappy, value: seconds)
                Text("Next set starts by itself").font(Theme.caption).foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button(action: onAdd) {
                Text("+15 s")
                    .font(Theme.body.weight(.semibold))
                    .frame(minWidth: 64, minHeight: 44)
                    .background(Theme.surfaceRaised, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add 15 seconds of rest")
            .accessibilityIdentifier("addRest")
        }
        .padding(14)
        .background(Theme.surfaceRaised.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("restCountdown")
    }
}

/// Reads only the per-frame state, so frame updates invalidate just this view.
private struct LiveSkeleton: View {
    let model: WorkoutModel

    var body: some View {
        SkeletonOverlay(frame: model.frame, faulty: model.faultyLandmarks)
    }
}
