import Foundation
import Testing
@testable import Juicer

struct CatalogTests {
    @Test func idsAreUniqueKebabCase() {
        let ids = Catalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for id in ids {
            #expect(id.range(of: "^[a-z0-9]+(-[a-z0-9]+)*$", options: .regularExpression) != nil, "\(id)")
        }
    }

    @Test func everyCategoryHasSwitches() {
        for category in Category.allCases {
            #expect(!Catalog.items(in: category).isEmpty, "\(category)")
        }
    }

    @Test func liteIsPartOfMax() {
        for item in Catalog.all where Preset.lite.target(for: item) == true {
            #expect(Preset.max.target(for: item) == true, "\(item.id)")
        }
    }

    @Test func presetsLeaveOptInAlone() {
        for item in Catalog.all where item.level == .optIn {
            #expect(Preset.lite.target(for: item) == nil)
            #expect(Preset.max.target(for: item) == nil)
            #expect(Preset.appleDefaults.target(for: item, changedByJuicer: true) == false)
        }
    }

    @Test func appleDefaultsRestoresOnlyWhatJuicerChanged() {
        #expect(Catalog.all.allSatisfy { Preset.appleDefaults.target(for: $0, changedByJuicer: true) == false })
        #expect(Catalog.all.allSatisfy { Preset.appleDefaults.target(for: $0, changedByJuicer: false) == nil })
    }

    @Test func highRiskSwitchesAreOptIn() {
        for item in Catalog.all where item.risk == .high {
            #expect(item.level == .optIn, "\(item.id)")
        }
    }

    @Test func systemDomainsNeedAdmin() {
        for item in Catalog.all {
            guard case .prefs(let keys) = item.mechanism else { continue }
            #expect(!keys.isEmpty)
            for key in keys where key.domain.hasPrefix("/") {
                #expect(key.needsAdmin, "\(item.id) \(key.domain)")
                #expect(item.needsAdmin)
            }
        }
    }

    @Test func settingsPanesHaveURLs() {
        for item in Catalog.all {
            guard let pane = item.settingsPane else { continue }
            #expect(URL(string: pane.url)?.scheme == "x-apple.systempreferences", "\(item.id)")
            #expect(!pane.instruction.isEmpty)
        }
    }

    @Test func solidWallpaperExists() {
        for item in Catalog.all {
            guard case .solidWallpaper(let file) = item.mechanism else { continue }
            #expect(FileManager.default.fileExists(atPath: Catalog.solidWallpaperDirectory + "/" + file))
        }
    }

    @Test func switchesHaveDescriptionsAndBelongToCategories() {
        for item in Catalog.all {
            #expect(!item.title.isEmpty, "\(item.id)")
            #expect(!item.summary.isEmpty, "\(item.id)")
            #expect(!item.saves.isEmpty, "\(item.id)")
            #expect(!item.savesDetail.isEmpty, "\(item.id)")
            #expect(!item.loses.isEmpty, "\(item.id)")
        }
        let categorized = Category.allCases.reduce(0) { $0 + Catalog.items(in: $1).count }
        #expect(categorized == Catalog.all.count)
    }

    @Test func adminFlagsMatchMechanisms() {
        for item in Catalog.all {
            let expected: Bool
            switch item.mechanism {
            case .prefs(let keys):
                expected = keys.contains { $0.domain.hasPrefix("/Library/") }
            case .pmset, .spotlightIndexing, .timeMachine:
                expected = true
            case .launchAgents, .solidWallpaper, .display, .settingsPane:
                expected = false
            }
            #expect(item.needsAdmin == expected, "\(item.id)")
        }
    }

    @Test func launchAgentSwitchesHaveValidUniqueLabels() {
        var seen: Set<String> = []
        for item in Catalog.all {
            guard case .launchAgents(let labels) = item.mechanism else { continue }
            #expect(!labels.isEmpty, "\(item.id)")
            for label in labels {
                #expect(label.hasPrefix("com.apple."), "\(item.id) \(label)")
                #expect(!label.hasSuffix(".plist"), "\(item.id) \(label)")
                #expect(seen.insert(label).inserted, "duplicate label \(label) in \(item.id)")
            }
        }
    }

    @Test func safariSwitchesHaveExpectedMetadata() {
        let safariItems = Catalog.items(in: .safari)
        #expect(!safariItems.isEmpty)
        for item in safariItems {
            #expect(!item.needsAdmin, "\(item.id)")
            if case .prefs(let keys) = item.mechanism {
                #expect(keys.allSatisfy { $0.domain == "com.apple.Safari" }, "\(item.id)")
                #expect(item.followUp == .relaunchApps, "\(item.id)")
                #expect(item.note?.contains("Full Disk Access") == true, "\(item.id)")
            }
        }
        let safeBrowsing = Catalog.item("safari-safe-browsing-off")
        #expect(safeBrowsing?.level == .optIn)
        #expect(safeBrowsing?.risk == .high)
    }

    @Test func levelsMatchPresetTargets() {
        for item in Catalog.all {
            switch item.level {
            case .lite:
                #expect(Preset.lite.target(for: item) == true, "\(item.id)")
                #expect(Preset.max.target(for: item) == true, "\(item.id)")
            case .max:
                #expect(Preset.lite.target(for: item) == false, "\(item.id)")
                #expect(Preset.max.target(for: item) == true, "\(item.id)")
            case .optIn:
                #expect(Preset.lite.target(for: item) == nil, "\(item.id)")
                #expect(Preset.max.target(for: item) == nil, "\(item.id)")
            }
        }
    }
}

struct ValueTests {
    @Test func parsesDefaultsOutput() {
        #expect(PrefValue.parse(type: "Type is boolean\n", value: "1\n") == .bool(true))
        #expect(PrefValue.parse(type: "Type is boolean", value: "0") == .bool(false))
        #expect(PrefValue.parse(type: "Type is integer", value: "300") == .int(300))
        #expect(PrefValue.parse(type: "Type is float", value: "0.1") == .float(0.1))
        #expect(PrefValue.parse(type: "Type is string", value: "scale\n") == .string("scale"))
        #expect(PrefValue.parse(type: "Type is dictionary", value: "{}") == nil)
    }

    @Test func matchesLoosely() {
        #expect(PrefValue.bool(false).matches(.int(0)))
        #expect(PrefValue.float(0.001).matches(.float(0.0010000000474974513)))
        #expect(!PrefValue.bool(true).matches(.bool(false)))
        #expect(!PrefValue.string("genie").matches(.string("scale")))
    }

    @Test func writeArguments() {
        #expect(PrefValue.bool(true).writeArguments == ["-bool", "true"])
        #expect(PrefValue.int(0).writeArguments == ["-int", "0"])
        #expect(PrefValue.float(0.1).writeArguments == ["-float", "0.1"])
        #expect(PrefValue.string("Off").writeArguments == ["-string", "Off"])
    }

    @Test func quotesShellWords() {
        #expect(shellQuote("com.apple.dock") == "com.apple.dock")
        #expect(shellQuote("Assistant Enabled") == "'Assistant Enabled'")
        #expect(shellQuote("it's") == "'it'\\''s'")
        #expect(shellQuote("") == "''")
    }
}

struct ParserTests {
    @Test func parsesPmset() {
        let values = Engine.parsePmset(macPmsetOutput)
        #expect(values["hibernatemode"] == 3)
        #expect(values["standby"] == 1)
        #expect(values["powernap"] == 1)
        #expect(values["womp"] == 0)
        #expect(values["sleep"] == 1)
        #expect(values["autopoweroff"] == nil)
        #expect(values["Sleep"] == nil)
    }

    @Test func parsesSpotlight() {
        #expect(Engine.parseSpotlight("/:\n\tIndexing enabled. \n") == true)
        #expect(Engine.parseSpotlight("/:\n\tIndexing disabled.\n") == false)
        #expect(Engine.parseSpotlight("/:\n\tError: unknown indexing state.\n") == nil)
    }

    @Test func parsesDisabledServices() {
        let output = """
        disabled services = {
        \t\t"com.apple.photoanalysisd" => disabled
        \t\t"com.apple.photoanalysisd.helper" => enabled
        \t\t"com.docker.helper" => enabled
        \t\t"com.example.old" => true
        \t}
        """
        #expect(Engine.parseDisabled(output) == ["com.apple.photoanalysisd", "com.example.old"])
    }

    @Test func adminScriptReportsEveryCommand() {
        let commands = [
            Command(executable: "/usr/bin/mdutil", arguments: ["-a", "-i", "off"], admin: true),
            Command(executable: "/usr/bin/defaults", arguments: ["write", "/Library/Preferences/x", "Key Name", "-bool", "false"], admin: true),
        ]
        let script = AppleScriptAdminRunner.script(for: commands)
        #expect(script.contains("/usr/bin/mdutil -a -i off >/dev/null 2>&1; echo \"@@juicer 0 $?\""))
        #expect(script.contains("'Key Name'"))
        #expect(AppleScriptAdminRunner.parse("@@juicer 0 0\r@@juicer 1 4", count: 2) == .finished([0, 4]))
        #expect(AppleScriptAdminRunner.parse("@@juicer 1 0", count: 2) == .finished([-1, 0]))
        #expect(AppleScriptAdminRunner.escape("say \"hi\" \\") == "say \\\"hi\\\" \\\\")
    }
}
