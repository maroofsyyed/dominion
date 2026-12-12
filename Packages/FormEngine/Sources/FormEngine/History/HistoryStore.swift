import Foundation

/// Set history on the device: one small JSON file per exercise. Plain files rather than a database
/// so the same code runs on Linux CI and ports to Android, and so the person can see their data in
/// the Files app. A few hundred bytes per set; read and written only between sets, never per frame.
public struct HistoryStore: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    private func file(for exerciseID: String) -> URL {
        directory.appendingPathComponent("\(exerciseID).json")
    }

    private static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    /// Every stored set for an exercise, oldest first. Unreadable files read as empty.
    public func records(for exerciseID: String) -> [SetRecord] {
        guard let data = try? Data(contentsOf: file(for: exerciseID)),
              let records = try? Self.decoder().decode([SetRecord].self, from: data) else { return [] }
        return records.sorted { $0.date < $1.date }
    }

    /// Adds a set, or replaces the stored one with the same id (a pain answer given later).
    public func save(_ record: SetRecord) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var records = self.records(for: record.exerciseID)
        if let i = records.firstIndex(where: { $0.id == record.id }) {
            records[i] = record
        } else {
            records.append(record)
        }
        try Self.encoder().encode(records).write(to: file(for: record.exerciseID), options: .atomic)
    }

    /// The most recent set, for the exercise list ("Last: 10 reps, 2 days ago").
    /// Every stored set, across exercises.
    public func allRecords() -> [SetRecord] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.flatMap { url -> [SetRecord] in
            guard let data = try? Data(contentsOf: url) else { return [] }
            return (try? Self.decoder().decode([SetRecord].self, from: data)) ?? []
        }
    }

    /// Deletes every stored set ("Delete all my data").
    public func deleteAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    public func latest(for exerciseID: String) -> SetRecord? {
        records(for: exerciseID).last
    }
}
