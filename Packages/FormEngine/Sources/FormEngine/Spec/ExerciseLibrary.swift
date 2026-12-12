import Foundation

/// The set of exercises the app can coach.
public struct ExerciseLibrary: Sendable {
    public let exercises: [ExerciseSpec]

    public init(exercises: [ExerciseSpec]) {
        self.exercises = exercises
    }

    /// Loads and validates every `*.json` spec in a directory, sorted by file name.
    public init(directory: URL) throws {
        let files = try FileManager.default
            .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let decoder = JSONDecoder()
        var specs: [ExerciseSpec] = []
        for file in files {
            let spec = try decoder.decode(ExerciseSpec.self, from: Data(contentsOf: file))
            try spec.validate()
            specs.append(spec)
        }
        self.exercises = specs
    }

    /// The exercises that ship inside this package.
    public static func bundled() throws -> ExerciseLibrary {
        guard let url = Bundle.module.url(forResource: "Exercises", withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try ExerciseLibrary(directory: url)
    }

    public subscript(id: String) -> ExerciseSpec? {
        exercises.first { $0.id == id }
    }

    public func exercises(in category: ExerciseCategory) -> [ExerciseSpec] {
        exercises.filter { $0.category == category }
    }

    /// Exercises in a category the person can do with what they have (nil: no filter, show all).
    public func exercises(in category: ExerciseCategory, owning equipment: Set<Equipment>?) -> [ExerciseSpec] {
        exercises(in: category).filter { spec in
            guard let equipment else { return true }
            return (spec.requires ?? []).allSatisfy(equipment.contains)
        }
    }
}
