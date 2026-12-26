import AimeterCore
import Foundation

struct CLIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Runs the aimeter binary bundled in Contents/Helpers. All provider and
/// credential logic stays there; the app only renders its JSON.
enum CLI {
    private static let executable = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/aimeter")
    private static let timeout: TimeInterval = 60

    static func fetch() async throws -> [Panel] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result { try Panel.decodeList(try run(arguments: ["-json"])) })
            }
        }
    }

    static func fetchCredSources() async -> [String: String] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let text = (try? String(data: run(arguments: ["-show-creds"]), encoding: .utf8)) ?? ""
                continuation.resume(returning: parseCredSources(text))
            }
        }
    }

    /// Writes a .command file, which macOS opens in the user's terminal app.
    static func terminalScript(arguments: String) throws -> URL {
        let quoted = "'" + executable.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("aimeter\(arguments).command")
        try "#!/bin/sh\nexec \(quoted) \(arguments)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }

    private static func run(arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        // Apps started by Finder get a bare PATH; the Alibaba provider needs `bl`.
        env["PATH"] = [
            NSHomeDirectory() + "/.local/bin", "/opt/homebrew/bin", "/usr/local/bin",
            env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin",
        ].joined(separator: ":")
        process.environment = env
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let stdout = Pipe()
        process.standardOutput = stdout

        try process.run()
        let watchdog = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        watchdog.cancel()

        if process.terminationReason == .uncaughtSignal {
            throw CLIError(message: "aimeter timed out or crashed")
        }
        guard process.terminationStatus == 0 else {
            throw CLIError(message: "aimeter exited with code \(process.terminationStatus)")
        }
        return data
    }
}
