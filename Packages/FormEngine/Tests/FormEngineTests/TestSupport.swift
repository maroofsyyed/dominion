import Foundation
@testable import FormEngine

extension Array where Element == FormEvent {
    var completedReps: [RepSummary] {
        compactMap { if case let .repCompleted(r) = $0 { return r } else { return nil } }
    }
    var partialReps: [PartialRep] {
        compactMap { if case let .partialRep(p) = $0 { return p } else { return nil } }
    }
    var faults: [FaultEvent] {
        compactMap { if case let .fault(f) = $0 { return f } else { return nil } }
    }
}

enum Fixtures {
    static let library: ExerciseLibrary = {
        do { return try ExerciseLibrary.bundled() } catch { fatalError("Bundled library failed to load: \(error)") }
    }()

    static func spec(_ id: String) -> ExerciseSpec {
        guard let spec = library[id] else { fatalError("Missing spec \(id)") }
        return spec
    }

    static var noSmoothing: FormEngine.Configuration {
        var c = FormEngine.Configuration()
        c.smoothing = false
        return c
    }
}
