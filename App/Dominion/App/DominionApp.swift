import SwiftUI
import FormEngine

@main
struct DominionApp: App {
    @State private var library: Result<ExerciseLibrary, Error> = Result { try ExerciseLibrary.bundled() }
    /// Safety questions answered (and advice acknowledged, if any answer was yes).
    @State private var screened = AppData.screening?.isComplete == true

    var body: some Scene {
        WindowGroup {
            Group {
                switch library {
                case let .success(library):
                    if screened {
                        ExercisePickerView(library: library)
                    } else {
                        OnboardingView { record in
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
