import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class JuicerModel {
    let engine: Engine
    let store: SavedStore

    private(set) var states: [String: SwitchState] = [:]
    /// Switches Juicer turned on and can restore.
    private(set) var savedIDs: Set<String> = []
    /// Switches that read as off but still have changes from Juicer to undo.
    private(set) var partlyOnIDs: Set<String> = []
    /// The partly-on switches the chosen preset turns off completely.
    private var restoringIDs: Set<String> = []
    var desired: [String: Bool] = [:]
    private(set) var isLoading = false
    private(set) var isApplying = false
    var report: ApplyReport?
    /// Settings-pane switches the last chosen preset asks the user to change by hand.
    private(set) var checklist: [Switch] = []
    private(set) var lastPreset: Preset?

    init(engine: Engine, store: SavedStore) {
        self.engine = engine
        self.store = store
    }

    static func live() -> JuicerModel {
        JuicerModel(engine: Engine(platform: LivePlatform()), store: SavedStore(url: SavedStore.defaultURL))
    }

    // MARK: - State

    func refresh() async {
        guard !isLoading, !isApplying else { return }
        isLoading = true
        defer { isLoading = false }
        await reload()
        checklist = []
        lastPreset = nil
    }

    private func reload() async {
        let engine = engine
        let saved = await store.all()
        var fresh: [String: SwitchState] = [:]
        var partlyOn: Set<String> = []
        @Sendable func read(_ item: Switch) async -> (id: String, state: SwitchState, isPartlyOn: Bool) {
            let state = await engine.state(of: item)
            guard state == .off, let value = saved[item.id] else { return (item.id, state, false) }
            return (item.id, state, await engine.hasChangesToUndo(item, saved: value))
        }
        // Reading runs blocking processes, so only a few run at once to keep Swift's
        // cooperative threads free.
        await withTaskGroup(of: (id: String, state: SwitchState, isPartlyOn: Bool).self) { group in
            var pending = Catalog.all[...]
            for _ in 0..<4 {
                guard let item = pending.popFirst() else { break }
                group.addTask { await read(item) }
            }
            for await result in group {
                fresh[result.id] = result.state
                if result.isPartlyOn { partlyOn.insert(result.id) }
                if let item = pending.popFirst() {
                    group.addTask { await read(item) }
                }
            }
        }
        states = fresh
        savedIDs = Set(saved.keys)
        partlyOnIDs = partlyOn
        restoringIDs = []
        desired = fresh.compactMapValues(\.isOn)
    }

    func state(_ item: Switch) -> SwitchState? { states[item.id] }

    func isAvailable(_ item: Switch) -> Bool {
        if case .unavailable = states[item.id] { return false }
        return true
    }

    func isPending(_ item: Switch) -> Bool {
        guard let current = states[item.id]?.isOn, let wanted = desired[item.id] else { return false }
        return current != wanted || (!wanted && restoringIDs.contains(item.id))
    }

    var pendingChanges: [Change] {
        Catalog.all.compactMap { item in
            guard isPending(item), let wanted = desired[item.id] else { return nil }
            return Change(id: item.id, turnOn: wanted)
        }
    }

    func onCount(_ items: [Switch]) -> Int { items.filter { states[$0.id] == .on }.count }

    func toggleCount(_ items: [Switch]) -> Int { items.filter { states[$0.id]?.isOn != nil }.count }

    // MARK: - Presets

    func choose(_ preset: Preset) {
        for item in Catalog.all where states[item.id]?.isOn != nil {
            if let value = target(preset, item) { desired[item.id] = value }
        }
        restoringIDs = Set(Catalog.all.filter { partlyOnIDs.contains($0.id) && target(preset, $0) == false }.map(\.id))
        lastPreset = preset
        // Lite and Max list the manual switches they turn on; Apple Defaults lists all of them to undo.
        checklist = Catalog.all.filter { item in
            guard item.isManual, isAvailable(item) else { return false }
            return preset == .appleDefaults || target(preset, item) == true
        }
    }

    private func target(_ preset: Preset, _ item: Switch) -> Bool? {
        preset.target(for: item, changedByJuicer: savedIDs.contains(item.id))
    }

    /// The preset the switches currently match, or nil for a custom selection.
    var matchingPreset: Preset? {
        guard !desired.isEmpty else { return nil }
        return Preset.allCases.first { preset in
            Catalog.all.allSatisfy { item in
                guard let wanted = desired[item.id] else { return true }
                if let value = target(preset, item) {
                    let leftovers = !value && partlyOnIDs.contains(item.id) && !restoringIDs.contains(item.id)
                    return wanted == value && !leftovers
                }
                // Apple Defaults also means nothing new is about to change.
                return preset != .appleDefaults || wanted == states[item.id]?.isOn
            }
        }
    }

    func discard() {
        desired = states.compactMapValues(\.isOn)
        restoringIDs = []
        checklist = []
        lastPreset = nil
    }

    // MARK: - Applying

    func apply() async {
        guard !isApplying, !isLoading else { return }
        let changes = pendingChanges
        guard !changes.isEmpty else { return }
        isApplying = true
        let result = await engine.apply(changes, store: store)
        await reload()
        isApplying = false
        report = result
    }

    func openSettings(_ pane: SettingsPane) {
        if let url = URL(string: pane.url), NSWorkspace.shared.open(url) { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }

    func openFullDiskAccess() {
        openSettings(SettingsPane(
            location: "Privacy & Security › Full Disk Access",
            url: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
            instruction: ""))
    }

    func finishReport() {
        report = nil
    }

    func dismissChecklist() {
        checklist = []
        lastPreset = nil
    }
}
