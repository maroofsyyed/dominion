import FormEngine
import Foundation

/// Where Dominion keeps the person's data on the device. Nothing here leaves the phone.
enum AppData {
    /// Set history: Documents/History, one JSON file per exercise (visible in the Files app).
    static let history: HistoryStore = {
        #if DEBUG
        if DemoMode.isActive { return HistoryStore(directory: DemoMode.historyDirectory) }
        #endif
        let documents = (try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return HistoryStore(directory: documents.appendingPathComponent("History", isDirectory: true))
    }()

    /// Demo mode keeps its own answers, so a demo or UI-test launch never changes the person's real ones.
    private static var screeningKey: String {
        #if DEBUG
        if DemoMode.isActive { return "demo.screening.v1" }
        #endif
        return "screening.v1"
    }

    static var screening: ScreeningRecord? {
        get {
            guard let data = UserDefaults.standard.data(forKey: screeningKey) else { return nil }
            return try? JSONDecoder().decode(ScreeningRecord.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: screeningKey)
            } else {
                UserDefaults.standard.removeObject(forKey: screeningKey)
            }
        }
    }
}
