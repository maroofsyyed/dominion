import SwiftUI
import FormEngine

@main
struct DominionApp: App {
    @State private var library: Result<ExerciseLibrary, Error> = Result { try ExerciseLibrary.bundled() }

    var body: some Scene {
        WindowGroup {
            Group {
                switch library {
                case let .success(library):
                    ExercisePickerView(library: library)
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
