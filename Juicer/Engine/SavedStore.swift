import Foundation

struct SavedPref: Codable, Hashable, Sendable {
    var domain: String
    var key: String
    var currentHost: Bool
    /// nil when the key didn't exist.
    var value: PrefValue?

    func isSameKey(as other: SavedPref) -> Bool {
        domain == other.domain && key == other.key && currentHost == other.currentHost
    }
}

/// The value a switch had before Juicer changed it.
enum SavedValue: Codable, Hashable, Sendable {
    case prefs([SavedPref])
    case pmset([String: Int])
    /// The feature was enabled: Spotlight indexing, Time Machine or a launch agent.
    case enabled(Bool)
    /// The launch agents of a group that were already disabled before Juicer changed it.
    case disabledAgents([String])
    case wallpapers([String])
    case displayMode(DisplayMode)

    /// Adds preference keys the switch gained in a newer version of Juicer. Values already saved stay as they are.
    func addingMissingPrefs(from current: SavedValue) -> SavedValue {
        guard case .prefs(let saved) = self, case .prefs(let new) = current else { return self }
        return .prefs(saved + new.filter { pref in !saved.contains { $0.isSameKey(as: pref) } })
    }
}

/// Keeps saved values in Application Support so Apple Defaults can restore them after a relaunch.
actor SavedStore {
    private let url: URL
    private var values: [String: SavedValue]

    init(url: URL) {
        self.url = url
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: SavedValue].self, from: data) {
            values = decoded
        } else {
            values = [:]
        }
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Juicer", isDirectory: true).appendingPathComponent("saved-values.json")
    }

    func value(for id: String) -> SavedValue? { values[id] }

    func all() -> [String: SavedValue] { values }

    func set(_ value: SavedValue?, for id: String) throws {
        values[id] = value
        try persist()
    }

    private func persist() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(values).write(to: url, options: .atomic)
    }
}
