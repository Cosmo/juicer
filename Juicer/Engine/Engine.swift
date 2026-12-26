import Foundation

enum SwitchState: Equatable, Sendable {
    case on
    case off
    /// Changed in System Settings; Juicer can't read it.
    case manual
    case unavailable(String)
    case unknown(String)

    var isOn: Bool? {
        switch self {
        case .on: true
        case .off: false
        default: nil
        }
    }
}

enum Step: Hashable, Sendable {
    case command(Command)
    case setWallpaper([URL])
    case setDisplayMode(DisplayMode)
}

struct Change: Hashable, Sendable {
    var id: String
    var turnOn: Bool
}

enum Outcome: Equatable, Sendable {
    case done
    case failed(String)
    case skipped(String)
}

struct ApplyReport: Identifiable, Sendable {
    let id = UUID()
    var outcomes: [String: Outcome] = [:]
    var followUps: Set<FollowUp> = []
    var adminCancelled = false
}

/// Reads, applies and restores switches. All system access goes through `platform`.
struct Engine: Sendable {
    var platform: Platform

    private var shell: Shell { platform.shell }

    // MARK: - Reading state

    func state(of item: Switch) async -> SwitchState {
        if let reason = await unavailableReason(item) { return .unavailable(reason) }
        switch item.mechanism {
        case .prefs(let keys):
            let current = keys.map(readPref)
            return zip(keys, current).allSatisfy { key, value in value.map(key.value.matches) ?? false } ? .on : .off
        case .pmset(let settings):
            let current = pmsetValues()
            let present = settings.filter { current[$0.name] != nil }
            return present.allSatisfy { current[$0.name] == $0.value } ? .on : .off
        case .spotlightIndexing:
            guard let enabled = spotlightEnabled() else { return .unknown("Spotlight's state couldn't be read.") }
            return enabled ? .off : .on
        case .launchAgents(let labels):
            let disabled = disabledAgents()
            return installedAgents(labels).allSatisfy(disabled.contains) ? .on : .off
        case .timeMachine:
            return timeMachineEnabled() ? .off : .on
        case .solidWallpaper:
            let images = await platform.desktopImages()
            guard !images.isEmpty else { return .unknown("The desktop picture couldn't be read.") }
            return images.allSatisfy { $0.path.hasPrefix(Catalog.solidWallpaperDirectory + "/") } ? .on : .off
        case .display(let goal):
            guard let info = await platform.mainDisplay() else { return .unknown("No display found.") }
            return Self.satisfies(goal, info) ? .on : .off
        case .settingsPane:
            return .manual
        }
    }

    func unavailableReason(_ item: Switch) async -> String? {
        switch item.requirement {
        case .none: break
        case .sleep:
            // Each power switch needs its own main setting; a Raspberry Pi reports powernap and womp but not hibernatemode.
            guard case .pmset(let settings) = item.mechanism, let main = settings.first,
                  pmsetValues()[main.name] != nil else { return "This computer doesn't have this sleep setting." }
        case .appleSilicon:
            if !platform.cpuBrand().hasPrefix("Apple") { return "Apple Intelligence needs a Mac with Apple silicon." }
        case .noAppleSilicon:
            if platform.cpuBrand().hasPrefix("Apple") { return "This Mac can use Apple Intelligence. Turn it off in System Settings instead." }
        }
        switch item.mechanism {
        case .solidWallpaper(let file):
            if !platform.fileExists(Catalog.solidWallpaperDirectory + "/" + file) { return "The solid colour picture is missing." }
        case .display(let goal):
            guard let info = await platform.mainDisplay() else { return "No display found." }
            if !Self.satisfies(goal, info), Self.mode(for: goal, info) == nil { return "The display has no suitable mode." }
        case .timeMachine:
            if timeMachineAutoBackup() == nil { return "Time Machine isn't set up." }
        case .launchAgents(let labels):
            if installedAgents(labels).isEmpty { return "These services aren't part of this version of macOS." }
        default: break
        }
        return nil
    }

    // MARK: - Saving the current value

    func capture(_ item: Switch) async -> SavedValue? {
        switch item.mechanism {
        case .prefs(let keys):
            return .prefs(keys.map { SavedPref(domain: $0.domain, key: $0.key, currentHost: $0.currentHost, value: readPref($0)) })
        case .pmset(let settings):
            let current = pmsetValues()
            return .pmset(Dictionary(uniqueKeysWithValues: settings.compactMap { s in current[s.name].map { (s.name, $0) } }))
        case .spotlightIndexing:
            return spotlightEnabled().map(SavedValue.enabled)
        case .launchAgents(let labels):
            let disabled = disabledAgents()
            return .disabledAgents(labels.filter(disabled.contains))
        case .timeMachine:
            return .enabled(timeMachineEnabled())
        case .solidWallpaper:
            let images = await platform.desktopImages()
            return images.isEmpty ? nil : .wallpapers(images.map(\.path))
        case .display:
            return await platform.mainDisplay().map { .displayMode($0.current) }
        case .settingsPane:
            return nil
        }
    }

    // MARK: - Steps

    func applySteps(_ item: Switch) async -> [Step] {
        switch item.mechanism {
        case .prefs(let keys):
            return keys.map { .command(Self.write($0.domain, $0.key, $0.value, currentHost: $0.currentHost, admin: $0.needsAdmin)) }
        case .pmset(let settings):
            let current = pmsetValues()
            let present = settings.filter { current[$0.name] != nil }
            guard !present.isEmpty else { return [] }
            return [.command(Self.pmset(present.map { ($0.name, $0.value) }))]
        case .spotlightIndexing:
            return [.command(Command(executable: "/usr/bin/mdutil", arguments: ["-a", "-i", "off"], admin: true))]
        case .launchAgents(let labels):
            return installedAgents(labels).flatMap { label -> [Step] in
                let target = "gui/\(platform.userID)/\(label)"
                return [
                    .command(Command(executable: "/bin/launchctl", arguments: ["disable", target])),
                    // Fails when the agent isn't running, which is fine.
                    .command(Command(executable: "/bin/launchctl", arguments: ["bootout", target], mayFail: true)),
                ]
            }
        case .timeMachine:
            return [.command(Command(executable: "/usr/bin/tmutil", arguments: ["disable"], admin: true))]
        case .solidWallpaper(let file):
            return [.setWallpaper([URL(fileURLWithPath: Catalog.solidWallpaperDirectory + "/" + file)])]
        case .display(let goal):
            guard let info = await platform.mainDisplay(), let mode = Self.mode(for: goal, info) else { return [] }
            return [.setDisplayMode(mode)]
        case .settingsPane:
            return []
        }
    }

    enum RevertProblem: Error, Equatable {
        case nothingSaved
    }

    /// Steps that restore the saved value. Without a saved value, preference keys are deleted
    /// (so macOS uses its own default) and features Apple enables by default are enabled again.
    func revertSteps(_ item: Switch, saved: SavedValue?) -> Result<[Step], RevertProblem> {
        switch (item.mechanism, saved) {
        case (.prefs(let keys), .prefs(let values)):
            // A key without a saved entry was added in a newer version, so Juicer never changed it.
            return .success(keys.compactMap { key in
                guard let original = Self.original(of: key, in: values) else { return nil }
                return .command(Self.restore(key, to: original.value))
            })
        case (.prefs(let keys), _):
            return .success(keys.map { .command(Self.restore($0, to: nil)) })
        case (.pmset, .pmset(let values)):
            guard !values.isEmpty else { return .success([]) }
            return .success([.command(Self.pmset(values.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }))])
        case (.spotlightIndexing, .enabled(false)):
            return .success([])
        case (.spotlightIndexing, _):
            return .success([.command(Command(executable: "/usr/bin/mdutil", arguments: ["-a", "-i", "on"], admin: true))])
        case (.launchAgents, .enabled(false)):
            // Older saved values stored one flag per switch; false meant the agent was already disabled.
            return .success([])
        case (.launchAgents(let labels), .disabledAgents(let alreadyDisabled)):
            return .success(enableSteps(labels.filter { !alreadyDisabled.contains($0) }))
        case (.launchAgents(let labels), _):
            return .success(enableSteps(labels))
        case (.timeMachine, .enabled(true)):
            return .success([.command(Command(executable: "/usr/bin/tmutil", arguments: ["enable"], admin: true))])
        case (.timeMachine, .enabled(false)):
            return .success([])
        case (.solidWallpaper, .wallpapers(let paths)) where !paths.isEmpty:
            return .success([.setWallpaper(paths.map { URL(fileURLWithPath: $0) })])
        case (.display, .displayMode(let mode)):
            return .success([.setDisplayMode(mode)])
        case (.settingsPane, _):
            return .success([])
        default:
            return .failure(.nothingSaved)
        }
    }

    /// Whether a switch that reads as off still has changes from Juicer to undo. This happens when a newer
    /// version adds services or keys to a switch that was turned on before the update.
    func hasChangesToUndo(_ item: Switch, saved: SavedValue) async -> Bool {
        switch (item.mechanism, saved) {
        case (.launchAgents, .enabled(false)):
            return false
        case (.launchAgents(let labels), _):
            var alreadyDisabled: [String] = []
            if case .disabledAgents(let agents) = saved { alreadyDisabled = agents }
            let disabled = disabledAgents()
            return installedAgents(labels).contains { disabled.contains($0) && !alreadyDisabled.contains($0) }
        case (.prefs(let keys), .prefs(let values)):
            return keys.contains { key in
                guard let original = Self.original(of: key, in: values), let current = readPref(key) else { return false }
                return key.value.matches(current) && !(original.value.map(key.value.matches) ?? false)
            }
        default:
            return false
        }
    }

    private static func original(of key: PrefKey, in values: [SavedPref]) -> SavedPref? {
        values.first { $0.domain == key.domain && $0.key == key.key && $0.currentHost == key.currentHost }
    }

    // MARK: - Applying

    /// Saves current values, runs all admin commands behind one prompt, then the rest.
    func apply(_ changes: [Change], store: SavedStore) async -> ApplyReport {
        var report = ApplyReport()
        var plans: [(item: Switch, change: Change, steps: [Step], capturedNow: Bool)] = []

        for change in changes {
            guard let item = Catalog.item(change.id) else { continue }
            if item.isManual {
                report.outcomes[item.id] = .skipped("Change this in System Settings › \(item.settingsPane?.location ?? "").")
                continue
            }
            if change.turnOn {
                var capturedNow = false
                let earlier = await store.value(for: item.id)
                if let current = await capture(item) {
                    let saved = earlier?.addingMissingPrefs(from: current) ?? current
                    do {
                        if saved != earlier { try await store.set(saved, for: item.id) }
                        capturedNow = earlier == nil
                    } catch {
                        report.outcomes[item.id] = .failed("Couldn't save the current value: \(error.localizedDescription)")
                        continue
                    }
                }
                let steps = await applySteps(item)
                guard !steps.isEmpty else {
                    report.outcomes[item.id] = .skipped("Nothing to change on this computer.")
                    if capturedNow { try? await store.set(nil, for: item.id) }
                    continue
                }
                plans.append((item, change, steps, capturedNow))
            } else {
                switch revertSteps(item, saved: await store.value(for: item.id)) {
                case .success(let steps):
                    plans.append((item, change, steps, false))
                case .failure:
                    report.outcomes[item.id] = .skipped("Juicer has no saved value to restore. Change it in System Settings.")
                }
            }
        }

        // One password prompt for every admin command.
        let adminCommands = plans.flatMap { plan in plan.steps.compactMap { step -> Command? in
            if case .command(let command) = step, command.admin { return command }
            return nil
        } }
        var adminStatuses: [Command: [Int32]] = [:]
        var adminProblem: String?
        if !adminCommands.isEmpty {
            switch platform.admin.run(adminCommands, prompt: "Juicer wants to change system settings.") {
            case .finished(let statuses):
                for (command, status) in zip(adminCommands, statuses) { adminStatuses[command, default: []].append(status) }
            case .cancelled:
                report.adminCancelled = true
                adminProblem = "Cancelled at the password prompt."
            case .failed(let message):
                adminProblem = message.isEmpty ? "The admin commands failed." : message
            }
        }

        for plan in plans {
            var failures: [String] = []
            var anySucceeded = false
            for step in plan.steps {
                switch step {
                case .command(let command) where command.admin:
                    if let problem = adminProblem {
                        failures.append(problem)
                    } else if let status = adminStatuses[command]?.first {
                        adminStatuses[command]?.removeFirst()
                        if status == 0 { anySucceeded = true } else if !command.mayFail { failures.append("\(command.shellLine) exited with \(status)") }
                    }
                case .command(let command):
                    let result = shell.run(command.executable, command.arguments)
                    if result.succeeded {
                        anySucceeded = true
                    } else if !command.mayFail {
                        let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                        failures.append(message.isEmpty ? "\(command.shellLine) exited with \(result.status)" : message)
                    }
                case .setWallpaper(let urls):
                    if await platform.setDesktopImages(urls) { anySucceeded = true } else { failures.append("Couldn't set the desktop picture.") }
                case .setDisplayMode(let mode):
                    if await platform.setMainDisplayMode(mode) { anySucceeded = true } else { failures.append("Couldn't change the display mode.") }
                }
            }

            if failures.isEmpty {
                report.outcomes[plan.item.id] = .done
                report.followUps.insert(plan.item.followUp)
                if !plan.change.turnOn { try? await store.set(nil, for: plan.item.id) }
            } else {
                report.outcomes[plan.item.id] = .failed(failures.joined(separator: "\n"))
                if anySucceeded { report.followUps.insert(plan.item.followUp) }
                // Nothing changed, so the saved value is still the current one; drop it so the next try saves afresh.
                if plan.capturedNow, !anySucceeded { try? await store.set(nil, for: plan.item.id) }
            }
        }

        if report.followUps.contains(.restartDock) { _ = shell.run("/usr/bin/killall", ["Dock"]) }
        if report.followUps.contains(.restartFinder) { _ = shell.run("/usr/bin/killall", ["Finder"]) }
        report.followUps.remove(.none)
        return report
    }

    // MARK: - Preferences

    private func defaultsArguments(_ currentHost: Bool, _ rest: [String]) -> [String] {
        (currentHost ? ["-currentHost"] : []) + rest
    }

    func readPref(_ key: PrefKey) -> PrefValue? {
        let type = shell.run("/usr/bin/defaults", defaultsArguments(key.currentHost, ["read-type", key.domain, key.key]))
        guard type.succeeded else { return nil }
        let value = shell.run("/usr/bin/defaults", defaultsArguments(key.currentHost, ["read", key.domain, key.key]))
        guard value.succeeded else { return nil }
        return PrefValue.parse(type: type.stdout, value: value.stdout)
    }

    static func write(_ domain: String, _ key: String, _ value: PrefValue, currentHost: Bool, admin: Bool) -> Command {
        Command(
            executable: "/usr/bin/defaults",
            arguments: (currentHost ? ["-currentHost"] : []) + ["write", domain, key] + value.writeArguments,
            admin: admin)
    }

    static func restore(_ key: PrefKey, to value: PrefValue?) -> Command {
        if let value { return write(key.domain, key.key, value, currentHost: key.currentHost, admin: key.needsAdmin) }
        return Command(
            executable: "/usr/bin/defaults",
            arguments: (key.currentHost ? ["-currentHost"] : []) + ["delete", key.domain, key.key],
            admin: key.needsAdmin, mayFail: true)
    }

    // MARK: - pmset, mdutil, launchctl, tmutil

    func pmsetValues() -> [String: Int] {
        Self.parsePmset(shell.run("/usr/bin/pmset", ["-g"]).stdout)
    }

    static func parsePmset(_ output: String) -> [String: Int] {
        var values: [String: Int] = [:]
        for line in output.split(separator: "\n") {
            let words = line.split(whereSeparator: \.isWhitespace)
            guard words.count >= 2, let value = Int(words[1]), words[0].allSatisfy({ $0.isLetter || $0.isNumber }) else { continue }
            values[String(words[0])] = value
        }
        return values
    }

    static func pmset(_ settings: [(String, Int)]) -> Command {
        Command(executable: "/usr/bin/pmset", arguments: ["-a"] + settings.flatMap { [$0.0, String($0.1)] }, admin: true)
    }

    func spotlightEnabled() -> Bool? {
        Self.parseSpotlight(shell.run("/usr/bin/mdutil", ["-s", "/"]).stdout)
    }

    static func parseSpotlight(_ output: String) -> Bool? {
        if output.contains("Indexing enabled") { return true }
        if output.contains("Indexing disabled") { return false }
        return nil
    }

    /// Agents whose plist is installed. A disabled agent isn't loaded, so `launchctl print` can't find it.
    func installedAgents(_ labels: [String]) -> [String] {
        labels.filter { platform.fileExists("/System/Library/LaunchAgents/\($0).plist") }
    }

    func disabledAgents() -> Set<String> {
        Self.parseDisabled(shell.run("/bin/launchctl", ["print-disabled", "gui/\(platform.userID)"]).stdout)
    }

    private func enableSteps(_ labels: [String]) -> [Step] {
        labels.map { .command(Command(executable: "/bin/launchctl", arguments: ["enable", "gui/\(platform.userID)/\($0)"])) }
    }

    /// The labels `launchctl print-disabled` reports as disabled.
    static func parseDisabled(_ output: String) -> Set<String> {
        var disabled: Set<String> = []
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("\""), let end = trimmed.dropFirst().firstIndex(of: "\"") else { continue }
            if trimmed.hasSuffix("disabled") || trimmed.hasSuffix("true") {
                disabled.insert(String(trimmed[trimmed.index(after: trimmed.startIndex)..<end]))
            }
        }
        return disabled
    }

    func timeMachineEnabled() -> Bool { timeMachineAutoBackup() == true }

    /// nil when Time Machine has never been set up.
    func timeMachineAutoBackup() -> Bool? {
        let result = shell.run("/usr/bin/defaults", ["read", "/Library/Preferences/com.apple.TimeMachine", "AutoBackup"])
        guard result.succeeded else { return nil }
        return result.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "1"
    }

    // MARK: - Display modes

    static func satisfies(_ goal: DisplayGoal, _ info: DisplayInfo) -> Bool {
        let current = info.current
        switch goal {
        case .integerScale:
            if current.isOneToOne { return true }
            guard let native = info.native else { return false }
            return current.isHiDPI && current.pixelWidth == native.pixelWidth && current.pixelHeight == native.pixelHeight
        case .resolution(let width, let height):
            return current.isOneToOne && current.width == width && current.height == height
        }
    }

    /// The mode that reaches the goal, preferring the current refresh rate.
    static func mode(for goal: DisplayGoal, _ info: DisplayInfo) -> DisplayMode? {
        let candidates: [DisplayMode]
        switch goal {
        case .integerScale:
            guard let native = info.native else { return nil }
            let atNative = info.modes.filter { $0.pixelWidth == native.pixelWidth && $0.pixelHeight == native.pixelHeight }
            let hiDPI = atNative.filter(\.isHiDPI)
            let oneToOne = atNative.filter(\.isOneToOne)
            // A scaled HiDPI mode becomes the exact 2× mode; anything else becomes native 1×.
            if info.current.isHiDPI {
                candidates = hiDPI.isEmpty ? oneToOne : hiDPI
            } else {
                candidates = oneToOne.isEmpty ? hiDPI : oneToOne
            }
        case .resolution(let width, let height):
            candidates = info.modes.filter { $0.isOneToOne && $0.width == width && $0.height == height }
        }
        return candidates.min { abs($0.refreshRate - info.current.refreshRate) < abs($1.refreshRate - info.current.refreshRate) }
    }
}
