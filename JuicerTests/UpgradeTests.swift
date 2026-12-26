import Foundation
import Testing
@testable import Juicer

/// A switch was turned on, then a newer version of Juicer added services or keys to it.
@MainActor
struct UpgradeTests {
    private let platform = FakePlatform()
    private let store = temporaryStore()
    private let reports = "/Library/Application Support/CrashReporter/DiagnosticMessagesHistory"

    private func model(disabled labels: [String] = []) async -> JuicerModel {
        platform.fakeShell.respond("/bin/launchctl print-disabled gui/501",
                                   .ok(labels.map { "\t\t\"\($0)\" => disabled" }.joined(separator: "\n")))
        let model = JuicerModel(engine: Engine(platform: platform), store: store)
        await model.refresh()
        return model
    }

    @Test func appleDefaultsTurnsServicesBackOn() async throws {
        try await store.set(.disabledAgents([]), for: "home-off")
        let model = await model(disabled: ["com.apple.homed"])
        #expect(model.state(Catalog.item("home-off")!) == .off)
        #expect(model.pendingChanges.isEmpty)
        #expect(model.matchingPreset == nil)

        model.choose(.appleDefaults)
        #expect(model.pendingChanges == [Change(id: "home-off", turnOn: false)])
        #expect(model.matchingPreset == .appleDefaults)
        await model.apply()
        #expect(model.report?.outcomes["home-off"] == .done)
        #expect(platform.fakeShell.recordedCalls.contains("/bin/launchctl enable gui/501/com.apple.homed"))
        #expect(!model.savedIDs.contains("home-off"))
    }

    @Test func liteTurnsMaxServicesBackOn() async throws {
        try await store.set(.disabledAgents([]), for: "home-off")
        let model = await model(disabled: ["com.apple.homed"])
        model.choose(.lite)
        #expect(model.pendingChanges.contains(Change(id: "home-off", turnOn: false)))
        model.choose(.max)
        #expect(model.pendingChanges.contains(Change(id: "home-off", turnOn: true)))
        model.discard()
        #expect(model.pendingChanges.isEmpty)
    }

    @Test func servicesDisabledBeforeJuicerStayDisabled() async throws {
        try await store.set(.disabledAgents(["com.apple.homed"]), for: "home-off")
        let model = await model(disabled: ["com.apple.homed"])
        model.choose(.appleDefaults)
        #expect(model.pendingChanges.isEmpty)
    }

    @Test func undoingLeavesKeysJuicerNeverSaved() async throws {
        platform.fakeShell.pref(reports, "AutoSubmit", type: "boolean", value: "0")
        platform.fakeShell.pref(reports, "ThirdPartyDataSubmit", type: "boolean", value: "1")
        try await store.set(.prefs([SavedPref(domain: reports, key: "AutoSubmit", currentHost: false, value: .bool(true))]), for: "analytics-off")
        let model = await model()
        model.choose(.appleDefaults)
        #expect(model.pendingChanges == [Change(id: "analytics-off", turnOn: false)])
        await model.apply()
        #expect(platform.fakeAdmin.recordedBatches.flatMap { $0 }.map(\.shellLine) == [
            "/usr/bin/defaults write '\(reports)' AutoSubmit -bool true",
        ])
    }

    @Test func turningOnAgainSavesOnlyTheNewKeys() async throws {
        platform.fakeShell.pref(reports, "AutoSubmit", type: "boolean", value: "0")
        platform.fakeShell.pref(reports, "ThirdPartyDataSubmit", type: "boolean", value: "1")
        let earlier = SavedPref(domain: reports, key: "AutoSubmit", currentHost: false, value: .bool(true))
        try await store.set(.prefs([earlier]), for: "analytics-off")
        _ = await Engine(platform: platform).apply([Change(id: "analytics-off", turnOn: true)], store: store)
        #expect(await store.value(for: "analytics-off") == .prefs([
            earlier,
            SavedPref(domain: reports, key: "ThirdPartyDataSubmit", currentHost: false, value: .bool(true)),
            SavedPref(domain: reports, key: "SeedAutoSubmit", currentHost: false, value: nil),
        ]))
    }
}
