import FormEngine
import QuartzCore
import SwiftUI

/// "Set up your phone", once, before any exercise: three steps, then a live check that turns green when
/// the camera sees the whole body side-on. It runs the same camera pipeline and `SetupMonitor` a workout
/// uses, so green here means green in every workout.
@MainActor
@Observable
final class PhoneSetupModel {
    let spec: ExerciseSpec
    let pipeline: PoseSource
    private(set) var frame: PoseFrame?
    private(set) var instruction: String?
    private(set) var isReady = false
    private(set) var cameraUnavailable = false
    @ObservationIgnored private var monitor: SetupMonitor
    @ObservationIgnored private let inbox = OutputInbox()
    @ObservationIgnored private var stopped = false

    init(spec: ExerciseSpec) {
        self.spec = spec
        self.monitor = SetupMonitor(spec: spec)
        #if DEBUG
        self.pipeline = DemoMode.poseSource(for: spec) ?? CameraPipeline()
        #else
        self.pipeline = CameraPipeline()
        #endif
    }

    func start() async {
        pipeline.setExercise(spec)
        let inbox = self.inbox
        pipeline.onOutput = { [weak self] output in
            guard inbox.put(output) else { return }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let output = inbox.take() else { return }
                    self?.handle(output)
                }
            }
        }
        do {
            try await pipeline.prepare()
            // Skipped while the camera was being prepared: never start a camera nobody is looking at.
            guard !Task.isCancelled, !stopped else {
                pipeline.stop()
                return
            }
            pipeline.start()
            pipeline.setDetecting(true)
        } catch {
            cameraUnavailable = true
        }
    }

    func stop() {
        stopped = true
        pipeline.stop()
    }

    private func handle(_ output: PipelineOutput) {
        frame = output.frame
        let (check, stable) = monitor.update(output.frame, at: CACurrentMediaTime())
        if stable, !isReady {
            isReady = true
            Feedback.shared.play(.targetHit)
        }
        if !isReady, instruction != check.instruction { instruction = check.instruction }
    }
}

struct PhoneSetupView: View {
    let spec: ExerciseSpec
    var progress: Double = 0
    let onDone: () -> Void
    @State private var model: PhoneSetupModel?

    var body: some View {
        OnboardingStep(progress: progress, onBack: nil, title: "Set up your phone",
                       subtitle: "Hip height, about 2.5 m away, side-on. Once, so every workout starts in seconds.",
                       primaryTitle: "Continue", primaryID: "phoneSetupContinue", primaryEnabled: model?.isReady == true,
                       primary: finish, skipTitle: "Skip for now", skipID: "phoneSetupSkip", skip: finish) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.surface)
                if let model {
                    preview(model)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
                    SkeletonOverlay(frame: model.frame, faulty: [:])
                        .clipShape(RoundedRectangle(cornerRadius: Theme.corner))
                }
                VStack {
                    Spacer()
                    status
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(Theme.scrim, in: RoundedRectangle(cornerRadius: 14))
                        .padding(10)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Theme.corner)
                .stroke(model?.isReady == true ? Theme.accent : .clear, lineWidth: 3))
            .frame(height: 380)   // inside the step's scroll view a camera view has no height of its own
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("phoneSetupCheck")
        }
        .task {
            let m = PhoneSetupModel(spec: spec)
            model = m
            await m.start()
        }
        .onDisappear { model?.stop() }
    }

    @ViewBuilder private var status: some View {
        if model?.cameraUnavailable == true {
            Label("The camera isn't available. You can do this before your first set.", systemImage: "camera")
                .font(Theme.body)
        } else if model?.isReady == true {
            Label("Perfect. That's the spot.", systemImage: "checkmark.circle.fill")
                .font(Theme.body.weight(.semibold))
                .foregroundStyle(.white)
                .accessibilityIdentifier("phoneSetupReady")
        } else {
            Text(model?.instruction ?? "Looking for you…").font(Theme.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func preview(_ model: PhoneSetupModel) -> some View {
        if let session = model.pipeline.captureSession {
            CameraPreview(session: session)
        } else {
            #if DEBUG
            DemoBackdrop()
            #else
            Theme.surface
            #endif
        }
    }

    private func finish() {
        model?.stop()
        onDone()
    }
}
