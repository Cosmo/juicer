import Foundation

enum AdminOutcome: Equatable, Sendable {
    /// Exit status of each command, in order.
    case finished([Int32])
    case cancelled
    case failed(String)
}

/// Runs a batch of commands as root behind a single macOS password prompt.
protocol AdminRunner: Sendable {
    func run(_ commands: [Command], prompt: String) -> AdminOutcome
}

struct AppleScriptAdminRunner: AdminRunner {
    var shell: Shell = ProcessShell()

    func run(_ commands: [Command], prompt: String) -> AdminOutcome {
        guard !commands.isEmpty else { return .finished([]) }
        let script = Self.script(for: commands)
        let appleScript = "do shell script \"\(Self.escape(script))\" with prompt \"\(Self.escape(prompt))\" with administrator privileges"
        let result = shell.run("/usr/bin/osascript", ["-e", appleScript])
        if result.stderr.contains("-128") { return .cancelled }
        guard result.succeeded else { return .failed(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return Self.parse(result.stdout, count: commands.count)
    }

    static let marker = "@@juicer"

    /// Runs every command, even after a failure, and prints one marker line with its exit status.
    static func script(for commands: [Command]) -> String {
        commands.enumerated()
            .map { index, command in "\(command.shellLine) >/dev/null 2>&1; echo \"\(marker) \(index) $?\"" }
            .joined(separator: "; ")
    }

    static func parse(_ output: String, count: Int) -> AdminOutcome {
        var statuses = [Int32](repeating: -1, count: count)
        // `do shell script` returns carriage returns as line endings.
        for line in output.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let parts = line.split(separator: " ")
            guard parts.count == 3, parts[0] == marker, let index = Int(parts[1]), let status = Int32(parts[2]),
                  statuses.indices.contains(index) else { continue }
            statuses[index] = status
        }
        return .finished(statuses)
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}
