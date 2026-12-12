import SwiftUI
import FormEngine

@main
struct DominionApp: App {
    @State private var library: Result<ExerciseLibrary, Error>
    /// Safety questions answered (and advice acknowledged, if any answer was yes).
    @State private var screened: Bool

    init() {
        let library = Result { try ExerciseLibrary.bundled() }
        #if DEBUG
        DemoMode.applyLaunchArguments(library: try? library.get())
        #endif
        _library = State(initialValue: library)
        // Day one needs both the safety answers and the personalise answers. People who answered the
        // safety questions before personalise existed go through it once, with their answers pre-filled.
        _screened = State(initialValue: AppData.screening?.isComplete == true && AppData.profile != nil)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch library {
                case let .success(library):
                    if screened {
                        TodayView(library: library) { screened = false }
                    } else {
                        OnboardingView(library: library) { record in
                            AppData.screening = record
                            screened = true
                        }
                    }
                case let .failure(error):
                    ContentUnavailableView("Couldn't load exercises",
                                           systemImage: "exclamationmark.triangle",
                                           description: Text(String(describing: error)))
                }
            }
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
        }
    }
}
