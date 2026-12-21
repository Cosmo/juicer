import Foundation

enum Category: String, CaseIterable, Identifiable, Sendable {
    case visualEffects
    case animations
    case indexing
    case assistants
    case background
    case continuity
    case safari
    case power

    var id: String { rawValue }

    var title: String {
        switch self {
        case .visualEffects: "Visual Effects"
        case .animations: "Animations"
        case .indexing: "Indexing & Analysis"
        case .assistants: "Siri & Apple Intelligence"
        case .background: "Downloads, Sync & Analytics"
        case .continuity: "Continuity & Sharing"
        case .safari: "Safari"
        case .power: "Power & Sleep"
        }
    }

    var symbol: String {
        switch self {
        case .visualEffects: "sparkles"
        case .animations: "wind"
        case .indexing: "magnifyingglass"
        case .assistants: "waveform"
        case .background: "arrow.down"
        case .continuity: "dot.radiowaves.left.and.right"
        case .safari: "safari"
        case .power: "moon.fill"
        }
    }

    var summary: String {
        switch self {
        case .visualEffects: "Turn off transparency, motion and other effects the graphics processor has to draw."
        case .animations: "Make windows, Quick Look, the Dock and Mission Control respond without animating."
        case .indexing: "Stop background work that reads every file and photo."
        case .assistants: "Turn off assistants that keep services running in the background."
        case .background: "Control downloads, backups and sync that use the disk and network."
        case .continuity: "Turn off features for working with other Apple devices."
        case .safari: "Stop Safari from preloading pages, rendering Start Page previews and running background services."
        case .power: "Make sleep cheaper on slow storage."
        }
    }

    var footnote: String? {
        switch self {
        case .animations:
            "Turning a switch off brings back the standard animation."
        case .continuity:
            "These features may not work on a Raspberry Pi at all. Turning them off stops the services advertising and listening."
        case .safari:
            "Safari preference switches need Full Disk Access for Juicer and take effect when Safari reopens."
        case .power:
            "A switch is available only when this computer has that sleep setting."
        default:
            nil
        }
    }
}

enum Resource: String, Sendable, CaseIterable {
    case gpu = "GPU"
    case cpu = "CPU"
    case io = "Disk I/O"
    case network = "Network"
    case storage = "Storage"
    case memory = "Memory"
}

enum Risk: String, Sendable, Comparable {
    case low, medium, high

    private var rank: Int {
        switch self {
        case .low: 0
        case .medium: 1
        case .high: 2
        }
    }

    static func < (lhs: Risk, rhs: Risk) -> Bool { lhs.rank < rhs.rank }
}

/// The preset level a switch belongs to. `optIn` switches never change with Lite or Max;
/// Apple Defaults only turns off switches Juicer changed.
enum Level: Sendable {
    case lite, max, optIn
}

enum Preset: String, CaseIterable, Identifiable, Sendable {
    case lite, max, appleDefaults

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lite: "Lite"
        case .max: "Max"
        case .appleDefaults: "Apple Defaults"
        }
    }

    var summary: String {
        switch self {
        case .lite:
            "Visual effects, animations, telemetry, ads, Tips, Game Center, Safari preloading and Continuity helpers that don't fit a Raspberry Pi. You keep search, Photos and automatic updates."
        case .max:
            "Lite, plus Spotlight importers, media and Photos analysis, proactive ML, speech and translation, App Store updates, Screen Time, Family controls, widgets, News, HomeKit, stickers, Trial and Safari tab tiles. Search, Photos features, widgets and Home stop working."
        case .appleDefaults:
            "Puts back every setting Juicer changed. Settings you changed yourself stay as they are."
        }
    }

    /// The value a preset wants for a switch, or nil when the preset leaves it alone.
    /// Apple Defaults only turns off switches Juicer turned on, because only those have a saved value to restore.
    func target(for item: Switch, changedByJuicer: Bool = false) -> Bool? {
        switch (self, item.level) {
        case (.appleDefaults, _): changedByJuicer ? false : nil
        case (_, .optIn): nil
        case (.lite, .lite): true
        case (.lite, .max): false
        case (.max, _): true
        }
    }
}

/// What has to happen after a switch changes before the change is visible.
enum FollowUp: Int, Comparable, Sendable, CaseIterable {
    case none, restartDock, restartFinder, relaunchApps, logOut

    static func < (lhs: FollowUp, rhs: FollowUp) -> Bool { lhs.rawValue < rhs.rawValue }

    var label: String? {
        switch self {
        case .none: nil
        case .restartDock: "Restarts the Dock"
        case .restartFinder: "Restarts Finder"
        case .relaunchApps: "Apps pick it up when relaunched"
        case .logOut: "Takes effect after logging out"
        }
    }
}

enum Requirement: Sendable {
    case none
    /// The machine reports sleep settings through `pmset`.
    case sleep
    /// Apple Intelligence runs only on Apple silicon Macs.
    case appleSilicon
    /// Only where Apple Intelligence can't run, so its idle services are of no use.
    case noAppleSilicon
}

enum PrefValue: Codable, Hashable, Sendable {
    case bool(Bool)
    case int(Int)
    case float(Double)
    case string(String)

    var writeArguments: [String] {
        switch self {
        case .bool(let value): ["-bool", value ? "true" : "false"]
        case .int(let value): ["-int", String(value)]
        case .float(let value): ["-float", String(value)]
        case .string(let value): ["-string", value]
        }
    }

    /// Compares loosely, because `defaults` stores `-bool` and `-int` values
    /// interchangeably and floats round-trip with small errors.
    func matches(_ other: PrefValue) -> Bool {
        switch (numeric, other.numeric) {
        case let (lhs?, rhs?): abs(lhs - rhs) < 0.0001
        default: self == other
        }
    }

    private var numeric: Double? {
        switch self {
        case .bool(let value): value ? 1 : 0
        case .int(let value): Double(value)
        case .float(let value): value
        case .string: nil
        }
    }

    /// Parses the output of `defaults read-type` and `defaults read`.
    static func parse(type: String, value: String) -> PrefValue? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        switch type.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "Type is boolean": return .bool(trimmed == "1" || trimmed.lowercased() == "true")
        case "Type is integer": return Int(trimmed).map(PrefValue.int)
        case "Type is float": return Double(trimmed).map(PrefValue.float)
        case "Type is string": return .string(trimmed)
        default: return nil
        }
    }
}

struct PrefKey: Hashable, Sendable {
    var domain: String
    var key: String
    var currentHost: Bool = false
    var value: PrefValue

    /// Domains given as a path under /Library belong to the system and need admin rights.
    var needsAdmin: Bool { domain.hasPrefix("/Library/") }
}

struct PmsetSetting: Hashable, Sendable {
    var name: String
    var value: Int
}

enum DisplayGoal: Hashable, Sendable {
    /// The native resolution, or exactly half of it in HiDPI, or any 1× mode.
    case integerScale
    /// A 1× mode with this size.
    case resolution(width: Int, height: Int)
}

struct SettingsPane: Hashable, Sendable {
    var location: String
    var url: String
    var instruction: String
}

enum Mechanism: Sendable {
    case prefs([PrefKey])
    case pmset([PmsetSetting])
    case spotlightIndexing
    /// User launch agents, disabled in the user's launchd domain. The switch is on when all of them are disabled.
    case launchAgents([String])
    case timeMachine
    case solidWallpaper(String)
    case display(DisplayGoal)
    case settingsPane(SettingsPane)
}

struct Switch: Identifiable, Sendable {
    var id: String
    var title: String
    /// One short sentence shown under the title.
    var summary: String
    var category: Category
    var saves: [Resource]
    /// The longer explanation shown in the info popover.
    var savesDetail: String
    var loses: String
    var risk: Risk
    var level: Level
    var mechanism: Mechanism
    var followUp: FollowUp = .none
    var requirement: Requirement = .none
    /// The key or command hasn't been confirmed on macOS 26 or 27.
    var unverified: Bool = false
    var note: String?

    var needsAdmin: Bool {
        switch mechanism {
        case .prefs(let keys): keys.contains(where: \.needsAdmin)
        case .pmset, .spotlightIndexing, .timeMachine: true
        case .launchAgents, .solidWallpaper, .display, .settingsPane: false
        }
    }

    var isManual: Bool {
        if case .settingsPane = mechanism { return true }
        return false
    }

    var settingsPane: SettingsPane? {
        if case .settingsPane(let pane) = mechanism { return pane }
        return nil
    }
}
