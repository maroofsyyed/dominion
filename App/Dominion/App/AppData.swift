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

    /// The day-one answers (goal, level, days, focus). Demo mode keeps its own.
    private static var profileKey: String {
        #if DEBUG
        if DemoMode.isActive { return "demo.profile.v1" }
        #endif
        return "profile.v1"
    }

    static var profile: TrainingProfile? {
        get {
            guard let data = UserDefaults.standard.data(forKey: profileKey) else { return nil }
            return try? JSONDecoder().decode(TrainingProfile.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: profileKey)
            } else {
                UserDefaults.standard.removeObject(forKey: profileKey)
            }
        }
    }

    // MARK: - Settings (UserDefaults keys; demo mode uses its own so tests never change the real ones)

    static func settingsKey(_ name: String) -> String {
        #if DEBUG
        if DemoMode.isActive { return "demo.settings.\(name)" }
        #endif
        return "settings.\(name)"
    }

    /// Spoken coaching. On by default; the speaker button in a workout changes it for that workout.
    static var voiceCoaching: Bool {
        get { UserDefaults.standard.object(forKey: settingsKey("voiceCoaching")) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: settingsKey("voiceCoaching")) }
    }

    /// Hands-free commands start listening as each workout opens. Off by default (it asks for the microphone).
    static var voiceCommands: Bool {
        get { UserDefaults.standard.object(forKey: settingsKey("voiceCommands")) as? Bool ?? false }
        set { UserDefaults.standard.set(newValue, forKey: settingsKey("voiceCommands")) }
    }

    /// Recordings made in record mode: Documents/Traces (keypoints only).
    static var tracesDirectory: URL {
        let documents = (try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return documents.appendingPathComponent("Traces", isDirectory: true)
    }

    /// "Delete all my data": history, recordings, answers, profile and settings. Nothing else exists.
    static func deleteAll() throws {
        try history.deleteAll()
        #if DEBUG
        if DemoMode.isActive {
            // Demo never touches the person's real recordings.
            screening = nil
            profile = nil
            for name in ["voiceCoaching", "voiceCommands", "haptics"] {
                UserDefaults.standard.removeObject(forKey: settingsKey(name))
            }
            return
        }
        #endif
        if FileManager.default.fileExists(atPath: tracesDirectory.path) {
            try FileManager.default.removeItem(at: tracesDirectory)
        }
        screening = nil
        profile = nil
        for name in ["voiceCoaching", "voiceCommands", "haptics"] {
            UserDefaults.standard.removeObject(forKey: settingsKey(name))
        }
    }

    /// Today's plan for an exercise, the same everywhere (Today, the list, the workout): the 2-set
    /// first-session plan until there are sets from an earlier day, then Progression from history.
    static func plan(for spec: ExerciseSpec, library: ExerciseLibrary, now: Date = Date()) -> SessionPlan {
        let records = history.records(for: spec.id)
        let calendar = Calendar.current
        if records.allSatisfy({ calendar.isDate($0.date, inSameDayAs: now) }) {
            return Progression.firstPlan(for: spec, profile: profile, sets: FirstSession.sets)
        }
        return Progression.plan(for: spec, history: records, library: library, profile: profile, now: now)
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
