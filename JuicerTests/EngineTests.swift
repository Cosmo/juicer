import Foundation
import Testing
@testable import Juicer

struct EngineStateTests {
    @Test func prefsSwitchIsOnOnlyWhenEveryKeyMatches() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let widgets = Catalog.item("hide-desktop-widgets")!

        #expect(await engine.state(of: widgets) == .off)

        platform.fakeShell.pref("com.apple.WindowManager", "StandardHideWidgets", type: "boolean", value: "1")
        #expect(await engine.state(of: widgets) == .off)

        platform.fakeShell.pref("com.apple.WindowManager", "StageManagerHideWidgets", type: "boolean", value: "1")
        #expect(await engine.state(of: widgets) == .on)
    }

    @Test func currentHostKeysUseTheFlag() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        platform.fakeShell.pref("com.apple.screensaver", "idleTime", type: "integer", value: "0", currentHost: true)
        #expect(await engine.state(of: Catalog.item("no-screensaver")!) == .on)
    }

    @Test func powerSwitchesNeedSleepSettings() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let hibernation = Catalog.item("hibernation-off")!
        guard case .unavailable = await engine.state(of: hibernation) else {
            Issue.record("expected unavailable without pmset output")
            return
        }
        platform.fakeShell.respond("/usr/bin/pmset -g", .ok(macPmsetOutput))
        #expect(await engine.state(of: hibernation) == .off)
        #expect(await engine.state(of: Catalog.item("wake-on-network-off")!) == .on)
    }

    @Test func eachPowerSwitchNeedsItsOwnSetting() async {
        let platform = FakePlatform()
        platform.fakeShell.respond("/usr/bin/pmset -g", .ok(piPmsetOutput))
        let engine = Engine(platform: platform)
        // standby 0 alone must not make "Skip hibernation" look available and on.
        guard case .unavailable = await engine.state(of: Catalog.item("hibernation-off")!) else {
            Issue.record("expected hibernation-off to be unavailable without hibernatemode")
            return
        }
        #expect(await engine.state(of: Catalog.item("powernap-off")!) == .off)
        #expect(await engine.state(of: Catalog.item("wake-on-network-off")!) == .off)
        #expect(await engine.applySteps(Catalog.item("powernap-off")!) == [.command(Command(
            executable: "/usr/bin/pmset", arguments: ["-a", "powernap", "0"], admin: true))])
    }

    @Test func appleIntelligenceNeedsAppleSilicon() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let item = Catalog.item("apple-intelligence-off")!
        guard case .unavailable = await engine.state(of: item) else {
            Issue.record("expected unavailable on a Cortex-A76")
            return
        }
        platform.brand = "Apple M5 Max"
        #expect(await engine.state(of: item) == .manual)
    }

    @Test func spotlightAndLaunchAgents() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        platform.fakeShell.respond("/usr/bin/mdutil -s /", .ok("/:\n\tIndexing enabled.\n"))
        #expect(await engine.state(of: Catalog.item("spotlight-index-off")!) == .off)
        platform.fakeShell.respond("/bin/launchctl print-disabled gui/501", .ok("\"com.apple.photoanalysisd\" => disabled\n"))
        #expect(await engine.state(of: Catalog.item("photos-analysis-off")!) == .on)
    }

    @Test func agentGroupIsOnOnlyWhenEveryAgentIsDisabled() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let item = Catalog.item("ai-services-off")!
        platform.fakeShell.respond("/bin/launchctl print-disabled gui/501", .ok("""
        disabled services = {
        \t\t"com.apple.intelligenceplatformd" => disabled
        \t\t"com.apple.intelligenceflowd" => enabled
        \t}
        """))
        #expect(await engine.state(of: item) == .off)

        let all = [
            "intelligenceplatformd", "intelligencetasksd", "generativeexperiencesd",
            "intelligenceflowd", "intelligencecontextd", "visualintelligenced",
            "imageplaygroundd", "privatecloudcomputed", "GenerativeFunctions.agentstored",
            "ModelCatalogAgent", "knowledgeconstructiond", "textcomposerd",
            "siriusergroundingd",
        ]
        platform.fakeShell.respond("/bin/launchctl print-disabled gui/501",
                                   .ok(all.map { "\t\t\"com.apple.\($0)\" => disabled" }.joined(separator: "\n")))
        #expect(await engine.state(of: item) == .on)
    }

    @Test func aiServicesOnlyWithoutAppleSilicon() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let item = Catalog.item("ai-services-off")!
        #expect(await engine.state(of: item) == .off)
        platform.brand = "Apple M5 Max"
        guard case .unavailable = await engine.state(of: item) else {
            Issue.record("expected unavailable on Apple silicon")
            return
        }
    }

    @Test func timeMachineNeedsSetup() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let item = Catalog.item("time-machine-off")!
        guard case .unavailable = await engine.state(of: item) else {
            Issue.record("expected unavailable when Time Machine was never set up")
            return
        }
        platform.fakeShell.respond("/usr/bin/defaults read /Library/Preferences/com.apple.TimeMachine AutoBackup", .ok("1\n"))
        #expect(await engine.state(of: item) == .off)
        platform.fakeShell.respond("/usr/bin/defaults read /Library/Preferences/com.apple.TimeMachine AutoBackup", .ok("0\n"))
        #expect(await engine.state(of: item) == .on)
    }

    @Test func wallpaperIsOnForSolidColours() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let item = Catalog.item("solid-wallpaper")!
        #expect(await engine.state(of: item) == .off)
        platform.wallpapers = [URL(fileURLWithPath: Catalog.solidWallpaperDirectory + "/Black.png")]
        #expect(await engine.state(of: item) == .on)
    }
}

struct EngineApplyTests {
    @Test func applySavesValuesAndBatchesAdminCommands() async throws {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let store = temporaryStore()
        platform.fakeShell.pref("com.apple.dock", "magnification", type: "boolean", value: "1")

        let report = await engine.apply([
            Change(id: "dock-magnification-off", turnOn: true),
            Change(id: "analytics-off", turnOn: true),
            Change(id: "mission-control-fast", turnOn: true),
        ], store: store)

        #expect(report.outcomes["dock-magnification-off"] == .done)
        #expect(report.outcomes["analytics-off"] == .done)
        #expect(report.outcomes["mission-control-fast"] == .done)
        #expect(report.followUps == [.restartDock])

        // One prompt with just the admin commands.
        let batches = platform.fakeAdmin.recordedBatches
        #expect(batches.count == 1)
        #expect(batches.first?.map(\.shellLine) == [
            "/usr/bin/defaults write '/Library/Application Support/CrashReporter/DiagnosticMessagesHistory' AutoSubmit -bool false",
            "/usr/bin/defaults write '/Library/Application Support/CrashReporter/DiagnosticMessagesHistory' ThirdPartyDataSubmit -bool false",
            "/usr/bin/defaults write '/Library/Application Support/CrashReporter/DiagnosticMessagesHistory' SeedAutoSubmit -bool false",
        ])

        let calls = platform.fakeShell.recordedCalls
        #expect(calls.contains("/usr/bin/defaults write com.apple.dock magnification -bool false"))
        #expect(calls.contains("/usr/bin/defaults write com.apple.dock expose-animation-duration -float 0.1"))
        #expect(calls.filter { $0 == "/usr/bin/killall Dock" }.count == 1)

        // Saved before the change: magnification was on, the animation key didn't exist.
        #expect(await store.value(for: "dock-magnification-off") == .prefs([
            SavedPref(domain: "com.apple.dock", key: "magnification", currentHost: false, value: .bool(true)),
        ]))
        #expect(await store.value(for: "mission-control-fast") == .prefs([
            SavedPref(domain: "com.apple.dock", key: "expose-animation-duration", currentHost: false, value: nil),
        ]))
    }

    @Test func revertRestoresSavedValuesAndForgetsThem() async throws {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let store = temporaryStore()
        try await store.set(.prefs([SavedPref(domain: "com.apple.dock", key: "magnification", currentHost: false, value: .bool(true))]),
                            for: "dock-magnification-off")
        try await store.set(.prefs([SavedPref(domain: "com.apple.dock", key: "expose-animation-duration", currentHost: false, value: nil)]),
                            for: "mission-control-fast")

        let report = await engine.apply([
            Change(id: "dock-magnification-off", turnOn: false),
            Change(id: "mission-control-fast", turnOn: false),
        ], store: store)

        #expect(report.outcomes.values.allSatisfy { $0 == .done })
        let calls = platform.fakeShell.recordedCalls
        #expect(calls.contains("/usr/bin/defaults write com.apple.dock magnification -bool true"))
        #expect(calls.contains("/usr/bin/defaults delete com.apple.dock expose-animation-duration"))
        #expect(await store.all().isEmpty)
    }

    @Test func revertWithoutSavedValueDeletesPrefsButNotPmset() async {
        let engine = Engine(platform: FakePlatform())
        let prefs = engine.revertSteps(Catalog.item("smooth-scroll-off")!, saved: nil)
        #expect(prefs == .success([.command(Command(
            executable: "/usr/bin/defaults", arguments: ["delete", "NSGlobalDomain", "NSScrollAnimationEnabled"], mayFail: true))]))
        #expect(engine.revertSteps(Catalog.item("hibernation-off")!, saved: nil) == .failure(.nothingSaved))
        #expect(engine.revertSteps(Catalog.item("display-integer-scale")!, saved: nil) == .failure(.nothingSaved))
        #expect(engine.revertSteps(Catalog.item("spotlight-index-off")!, saved: .enabled(false)) == .success([]))
    }

    @Test func agentGroupRevertKeepsAgentsThatWereAlreadyDisabled() async throws {
        let platform = FakePlatform()
        platform.fakeShell.respond("/bin/launchctl print-disabled gui/501", .ok("\t\t\"com.apple.sirittsd\" => disabled\n"))
        let engine = Engine(platform: platform)
        let store = temporaryStore()
        let item = Catalog.item("siri-services-off")!

        let report = await engine.apply([Change(id: item.id, turnOn: true)], store: store)
        #expect(report.outcomes[item.id] == .done)
        #expect(await store.value(for: item.id) == .disabledAgents(["com.apple.sirittsd"]))
        let calls = platform.fakeShell.recordedCalls
        #expect(calls.contains("/bin/launchctl disable gui/501/com.apple.campo"))
        #expect(calls.contains("/bin/launchctl bootout gui/501/com.apple.campo"))

        let revert = engine.revertSteps(item, saved: await store.value(for: item.id))
        let enabled = (try? revert.get())?.compactMap { step -> String? in
            if case .command(let command) = step { return command.arguments.last }
            return nil
        }
        #expect(enabled == [
            "gui/501/com.apple.campo", "gui/501/com.apple.assistantd", "gui/501/com.apple.siriinferenced",
            "gui/501/com.apple.siriknowledged", "gui/501/com.apple.assistant_cdmd",
            "gui/501/com.apple.assistant_service", "gui/501/com.apple.SiriTTSTrainingAgent",
        ])
    }

    @Test func singleAgentValuesFromEarlierVersionsStillRevert() {
        let engine = Engine(platform: FakePlatform())
        let item = Catalog.item("photos-analysis-off")!
        #expect(engine.revertSteps(item, saved: .enabled(false)) == .success([]))
        #expect(engine.revertSteps(item, saved: .enabled(true)) == .success([.command(Command(
            executable: "/bin/launchctl", arguments: ["enable", "gui/501/com.apple.photoanalysisd"]))]))
    }

    @Test func pmsetSetsOnlyKeysThisMachineHas() async {
        let platform = FakePlatform()
        platform.fakeShell.respond("/usr/bin/pmset -g", .ok(macPmsetOutput))
        let engine = Engine(platform: platform)
        let steps = await engine.applySteps(Catalog.item("hibernation-off")!)
        #expect(steps == [.command(Command(
            executable: "/usr/bin/pmset", arguments: ["-a", "hibernatemode", "0", "standby", "0"], admin: true))])
        #expect(await engine.capture(Catalog.item("hibernation-off")!) == .pmset(["hibernatemode": 3, "standby": 1]))
    }

    @Test func cancelledPasswordKeepsNothing() async {
        let platform = FakePlatform()
        platform.fakeAdmin.outcome = .cancelled
        platform.fakeShell.respond("/usr/bin/mdutil -s /", .ok("/:\n\tIndexing enabled.\n"))
        let engine = Engine(platform: platform)
        let store = temporaryStore()

        let report = await engine.apply([
            Change(id: "spotlight-index-off", turnOn: true),
            Change(id: "dock-launch-bounce-off", turnOn: true),
        ], store: store)

        #expect(report.adminCancelled)
        guard case .failed = report.outcomes["spotlight-index-off"] else {
            Issue.record("expected the admin switch to fail")
            return
        }
        #expect(report.outcomes["dock-launch-bounce-off"] == .done)
        #expect(await store.value(for: "spotlight-index-off") == nil)
        #expect(await store.value(for: "dock-launch-bounce-off") != nil)
    }

    @Test func savedValueIsKeptAcrossRepeatedApplies() async throws {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let store = temporaryStore()
        let original = SavedValue.prefs([SavedPref(domain: "com.apple.dock", key: "launchanim", currentHost: false, value: .bool(true))])
        try await store.set(original, for: "dock-launch-bounce-off")
        _ = await engine.apply([Change(id: "dock-launch-bounce-off", turnOn: true)], store: store)
        #expect(await store.value(for: "dock-launch-bounce-off") == original)
    }

    @Test func manualSwitchesAreSkipped() async {
        let engine = Engine(platform: FakePlatform())
        let report = await engine.apply([Change(id: "screen-time-off", turnOn: true)], store: temporaryStore())
        guard case .skipped = report.outcomes["screen-time-off"] else {
            Issue.record("expected skipped")
            return
        }
    }

    @Test func wallpaperRoundTrip() async {
        let platform = FakePlatform()
        let engine = Engine(platform: platform)
        let store = temporaryStore()
        let photo = platform.wallpapers

        _ = await engine.apply([Change(id: "solid-wallpaper", turnOn: true)], store: store)
        #expect(platform.wallpapers == [URL(fileURLWithPath: Catalog.solidWallpaperDirectory + "/Space Gray.png")])

        _ = await engine.apply([Change(id: "solid-wallpaper", turnOn: false)], store: store)
        #expect(platform.wallpapers == photo)
    }

    @Test func savedStorePersistsAcrossInstancesAndRecoversFromCorruptJSON() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("juicer-store-\(UUID().uuidString)")
        let url = directory.appendingPathComponent("saved-values.json")
        defer { try? FileManager.default.removeItem(at: directory) }

        let value = SavedValue.prefs([SavedPref(domain: "com.apple.dock", key: "launchanim", currentHost: false, value: .bool(true))])
        let writer = SavedStore(url: url)
        try await writer.set(value, for: "dock-launch-bounce-off")

        let reader = SavedStore(url: url)
        #expect(await reader.value(for: "dock-launch-bounce-off") == value)

        try Data("not json".utf8).write(to: url)
        let recovered = SavedStore(url: url)
        #expect(await recovered.all().isEmpty)
    }

    @Test func partialAdminBatchFailureMarksOnlyFailedSwitchAndDropsItsSavedValue() async {
        let platform = FakePlatform()
        platform.fakeShell.respond("/usr/bin/mdutil -s /", .ok("/:\n\tIndexing enabled.\n"))
        platform.fakeAdmin.outcome = .finished([0, 1, 1, 1])
        let engine = Engine(platform: platform)
        let store = temporaryStore()

        let report = await engine.apply([
            Change(id: "spotlight-index-off", turnOn: true),
            Change(id: "analytics-off", turnOn: true),
        ], store: store)

        #expect(report.outcomes["spotlight-index-off"] == .done)
        guard case .failed = report.outcomes["analytics-off"] else {
            Issue.record("expected analytics-off to fail")
            return
        }
        #expect(await store.value(for: "spotlight-index-off") != nil)
        #expect(await store.value(for: "analytics-off") == nil)
    }

    @Test func missingLaunchAgentsAndMissingWallpaperAreUnavailable() async {
        let platform = FakePlatform()
        platform.missingFiles = [
            "/System/Library/LaunchAgents/com.apple.photoanalysisd.plist",
            Catalog.solidWallpaperDirectory + "/Space Gray.png",
        ]
        let engine = Engine(platform: platform)

        guard case .unavailable = await engine.state(of: Catalog.item("photos-analysis-off")!) else {
            Issue.record("expected photos-analysis-off to be unavailable when plist is missing")
            return
        }
        guard case .unavailable = await engine.state(of: Catalog.item("solid-wallpaper")!) else {
            Issue.record("expected solid-wallpaper to be unavailable when image is missing")
            return
        }
    }
}

struct DisplayModeTests {
    static let native4K = DisplayMode(width: 3840, height: 2160, pixelWidth: 3840, pixelHeight: 2160, refreshRate: 60, isNative: true)
    static let hiDPI1080 = DisplayMode(width: 1920, height: 1080, pixelWidth: 3840, pixelHeight: 2160, refreshRate: 60)
    static let scaled1440 = DisplayMode(width: 2560, height: 1440, pixelWidth: 5120, pixelHeight: 2880, refreshRate: 60)
    static let plain1080 = DisplayMode(width: 1920, height: 1080, pixelWidth: 1920, pixelHeight: 1080, refreshRate: 60)
    static let modes = [native4K, hiDPI1080, scaled1440, plain1080]

    @Test func fractionalScalingIsOff() {
        #expect(!Engine.satisfies(.integerScale, DisplayInfo(current: Self.scaled1440, modes: Self.modes)))
        #expect(Engine.satisfies(.integerScale, DisplayInfo(current: Self.hiDPI1080, modes: Self.modes)))
        #expect(Engine.satisfies(.integerScale, DisplayInfo(current: Self.native4K, modes: Self.modes)))
        #expect(Engine.satisfies(.integerScale, DisplayInfo(current: Self.plain1080, modes: Self.modes)))
    }

    @Test func scaledHiDPIBecomesExact2x() {
        #expect(Engine.mode(for: .integerScale, DisplayInfo(current: Self.scaled1440, modes: Self.modes)) == Self.hiDPI1080)
    }

    @Test func lowerResolutionPicksOneToOne() {
        let info = DisplayInfo(current: Self.native4K, modes: Self.modes)
        #expect(!Engine.satisfies(.resolution(width: 1920, height: 1080), info))
        #expect(Engine.mode(for: .resolution(width: 1920, height: 1080), info) == Self.plain1080)
        #expect(!Engine.satisfies(.resolution(width: 1920, height: 1080), DisplayInfo(current: Self.hiDPI1080, modes: Self.modes)))
    }
}

struct LiveDefaultsTests {
    /// Uses the real `defaults` tool on a plist in a temporary folder.
    @Test func readWriteDeleteRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("juicer-defaults-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let domain = directory.appendingPathComponent("test").path
        let shell = ProcessShell()
        let engine = Engine(platform: LivePlatform(shell: shell))

        for value in [PrefValue.bool(true), .int(7), .float(0.25), .string("scale")] {
            let key = PrefKey(domain: domain, key: "Some Key", value: value)
            #expect(engine.readPref(key) == nil)
            let write = Engine.write(domain, key.key, value, currentHost: false, admin: false)
            #expect(shell.run(write.executable, write.arguments).succeeded)
            #expect(engine.readPref(key).map(value.matches) == true, "\(value)")
            let delete = Engine.restore(key, to: nil)
            #expect(shell.run(delete.executable, delete.arguments).succeeded)
        }
    }
}
