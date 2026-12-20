import Foundation

struct ShellResult: Equatable, Sendable {
    var status: Int32
    var stdout: String
    var stderr: String

    var succeeded: Bool { status == 0 }

    static func ok(_ stdout: String = "") -> ShellResult { ShellResult(status: 0, stdout: stdout, stderr: "") }
    static func failure(_ stderr: String, status: Int32 = 1) -> ShellResult { ShellResult(status: status, stdout: "", stderr: stderr) }
}

/// Runs a program with arguments, without a shell in between.
protocol Shell: Sendable {
    func run(_ executable: String, _ arguments: [String]) -> ShellResult
}

struct ProcessShell: Shell {
    func run(_ executable: String, _ arguments: [String]) -> ShellResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return .failure(error.localizedDescription, status: -1)
        }
        // Read in turn on this thread. The tools Juicer runs write far less to stderr than a pipe
        // holds, so stdout can't stall behind a full stderr pipe.
        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return ShellResult(
            status: process.terminationStatus,
            stdout: String(decoding: outputData, as: UTF8.self),
            stderr: String(decoding: errorData, as: UTF8.self))
    }
}

/// A command Juicer runs to change or restore a setting.
struct Command: Hashable, Sendable, CustomStringConvertible {
    var executable: String
    var arguments: [String]
    var admin: Bool = false
    /// A failure doesn't count as a failed switch, for example `launchctl bootout` of a job that isn't loaded.
    var mayFail: Bool = false

    var shellLine: String { ([executable] + arguments).map(shellQuote).joined(separator: " ") }

    var description: String { (admin ? "[admin] " : "") + shellLine }
}

func shellQuote(_ word: String) -> String {
    let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_./=:@%+,"))
    if !word.isEmpty, word.unicodeScalars.allSatisfy(safe.contains) { return word }
    return "'" + word.replacingOccurrences(of: "'", with: "'\\''") + "'"
}
