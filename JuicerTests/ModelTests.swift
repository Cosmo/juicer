import Foundation
import Testing
@testable import Juicer

@MainActor
struct ModelTests {
    private func model() async -> (JuicerModel, FakePlatform) {
        let platform = FakePlatform()
        platform.brand = "Apple M5 Max"
        let model = JuicerModel(engine: Engine(platform: platform), store: temporaryStore())
        await model.refresh()
        return (model, platform)
    }

    @Test func liteChecklistHasOnlyLiteManualSwitches() async {
        let (model, _) = await model()
        model.choose(.lite)
        #expect(model.checklist.map(\.id) == ["apple-intelligence-off"])
        model.choose(.max)
        #expect(model.checklist.map(\.id) == ["live-text-off", "apple-intelligence-off", "screen-time-off"])
        model.choose(.appleDefaults)
        #expect(model.checklist.count == Catalog.all.filter(\.isManual).count)
    }

    @Test func presetsLeaveOptInSwitchesAlone() async {
        let (model, _) = await model()
        model.desired["time-machine-off"] = true
        model.choose(.max)
        #expect(model.desired["time-machine-off"] == true)
        #expect(model.desired["photos-analysis-off"] == true)
        model.choose(.lite)
        #expect(model.desired["photos-analysis-off"] == false)
        #expect(model.desired["reduce-transparency"] == true)
        model.choose(.appleDefaults)
        // Juicer saved nothing, so Apple Defaults leaves the user's own choices alone.
        #expect(model.desired["time-machine-off"] == true)
    }

    @Test func appleDefaultsRestoresSavedSwitches() async throws {
        let platform = FakePlatform()
        platform.fakeShell.pref("com.apple.dock", "launchanim", type: "boolean", value: "0")
        platform.fakeShell.pref("com.apple.dock", "magnification", type: "boolean", value: "0")
        let store = temporaryStore()
        try await store.set(.prefs([SavedPref(domain: "com.apple.dock", key: "launchanim", currentHost: false, value: nil)]),
                            for: "dock-launch-bounce-off")
        let model = JuicerModel(engine: Engine(platform: platform), store: store)
        await model.refresh()
        #expect(model.matchingPreset == nil)
        model.choose(.appleDefaults)
        #expect(model.desired["dock-launch-bounce-off"] == false)
        #expect(model.desired["dock-magnification-off"] == true)
        #expect(model.matchingPreset == .appleDefaults)
    }

    @Test func matchingPresetFollowsSwitches() async {
        let (model, _) = await model()
        #expect(model.matchingPreset == .appleDefaults)
        model.choose(.lite)
        #expect(model.matchingPreset == .lite)
        model.desired["reduce-motion"] = false
        #expect(model.matchingPreset == nil)
        model.choose(.max)
        #expect(model.matchingPreset == .max)
    }

    @Test func pendingChangesFollowDesiredState() async {
        let (model, _) = await model()
        #expect(model.pendingChanges.isEmpty)
        model.desired["reduce-motion"] = true
        #expect(model.pendingChanges == [Change(id: "reduce-motion", turnOn: true)])
        model.discard()
        #expect(model.pendingChanges.isEmpty)
    }

    @Test func matchingPresetIsNilBeforeFirstRefresh() {
        let model = JuicerModel(engine: Engine(platform: FakePlatform()), store: temporaryStore())
        #expect(model.matchingPreset == nil)
    }

    @Test func applyRefreshesStateUpdatesSavedIDsAndKeepsChecklistOnDismiss() async {
        let (model, _) = await model()
        model.choose(.max)
        await model.apply()
        #expect(model.report != nil)
        #expect(!model.savedIDs.isEmpty)
        #expect(!model.checklist.isEmpty)
        model.finishReport()
        #expect(model.report == nil)
        #expect(!model.checklist.isEmpty)
        model.dismissChecklist()
        #expect(model.checklist.isEmpty)
        #expect(model.lastPreset == nil)
    }

    @Test func refreshClearsStaleChecklistAndPreset() async {
        let (model, _) = await model()
        model.choose(.lite)
        #expect(!model.checklist.isEmpty)
        #expect(model.lastPreset == .lite)
        await model.refresh()
        #expect(model.checklist.isEmpty)
        #expect(model.lastPreset == nil)
    }
}
