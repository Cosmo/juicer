import Foundation
@testable import Juicer

/// A shell that answers from a table keyed by the command line and records every call.
final class FakeShell: Shell, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: ShellResult] = [:]
    private(set) var calls: [String] = []

    func respond(_ line: String, _ result: ShellResult) {
        lock.withLock { responses[line] = result }
    }

    /// Answers `defaults read-type` and `defaults read` for one key.
    func pref(_ domain: String, _ key: String, type: String, value: String, currentHost: Bool = false) {
        let host = currentHost ? ["-currentHost"] : []
        respond(Command(executable: "/usr/bin/defaults", arguments: host + ["read-type", domain, key]).shellLine, .ok("Type is \(type)\n"))
        respond(Command(executable: "/usr/bin/defaults", arguments: host + ["read", domain, key]).shellLine, .ok(value + "\n"))
    }

    func run(_ executable: String, _ arguments: [String]) -> ShellResult {
        let line = Command(executable: executable, arguments: arguments).shellLine
        return lock.withLock {
            calls.append(line)
            let changes = [" write ", "killall", " delete ", "launchctl disable ", "launchctl enable "]
            return responses[line] ?? (changes.contains(where: line.contains) ? .ok() : .failure("not found"))
        }
    }

    var recordedCalls: [String] { lock.withLock { calls } }
}

final class FakeAdmin: AdminRunner, @unchecked Sendable {
    private let lock = NSLock()
    var outcome: AdminOutcome?
    private(set) var batches: [[Command]] = []

    func run(_ commands: [Command], prompt: String) -> AdminOutcome {
        lock.withLock {
            batches.append(commands)
            return outcome ?? .finished(commands.map { _ in 0 })
        }
    }

    var recordedBatches: [[Command]] { lock.withLock { batches } }
}

final class FakePlatform: Platform, @unchecked Sendable {
    private let lock = NSLock()
    let fakeShell = FakeShell()
    let fakeAdmin = FakeAdmin()
    var shell: Shell { fakeShell }
    var admin: AdminRunner { fakeAdmin }
    var userID: UInt32 { 501 }

    private var _brand = "Cortex-A76"
    var brand: String {
        get { lock.withLock { _brand } }
        set { lock.withLock { _brand = newValue } }
    }

    private var _display: DisplayInfo?
    var display: DisplayInfo? {
        get { lock.withLock { _display } }
        set { lock.withLock { _display = newValue } }
    }

    private var _wallpapers: [URL] = [URL(fileURLWithPath: "/Users/me/Pictures/photo.heic")]
    var wallpapers: [URL] {
        get { lock.withLock { _wallpapers } }
        set { lock.withLock { _wallpapers = newValue } }
    }

    private var _missingFiles: Set<String> = []
    var missingFiles: Set<String> {
        get { lock.withLock { _missingFiles } }
        set { lock.withLock { _missingFiles = newValue } }
    }

    private var _setModes: [DisplayMode] = []
    var setModes: [DisplayMode] { lock.withLock { _setModes } }

    func cpuBrand() -> String { brand }
    func fileExists(_ path: String) -> Bool { lock.withLock { !_missingFiles.contains(path) } }
    func mainDisplay() async -> DisplayInfo? { display }

    func setMainDisplayMode(_ mode: DisplayMode) async -> Bool {
        lock.withLock {
            _setModes.append(mode)
            _display?.current = mode
        }
        return true
    }

    func desktopImages() async -> [URL] { wallpapers }

    func setDesktopImages(_ urls: [URL]) async -> Bool {
        wallpapers = urls
        return true
    }
}

func temporaryStore() -> SavedStore {
    SavedStore(url: FileManager.default.temporaryDirectory
        .appendingPathComponent("juicer-tests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("saved-values.json"))
}

let macPmsetOutput = """
System-wide power settings:
Currently in use:
 standby              1
 Sleep On Power Button 1
 hibernatefile        /var/vm/sleepimage
 powernap             1
 networkoversleep     0
 disksleep            10
 sleep                1 (sleep prevented by sharingd, useractivityd, powerd)
 hibernatemode        3
 ttyskeepawake        1
 displaysleep         2
 tcpkeepalive         1
 powermode            0
 womp                 0
"""

/// `pmset -g` on a Pi 500+ with macOS 27.2.1: no hibernatemode, but powernap and womp.
let piPmsetOutput = """
System-wide power settings:
Currently in use:
 powernap             1
 womp                 1
 networkoversleep     0
 sleep                1 (sleep prevented by powerd, runningboardd)
 Sleep On Power Button 1
 ttyskeepawake        1
 tcpkeepalive         1
 disksleep            10
 standby              0
 displaysleep         10
"""
