import Darwin
import Foundation

struct AntigravityCLI: Sendable {
    var timeout: Duration = .seconds(30)

    func usage(at path: String) async throws -> Data {
        try Task.checkCancellation()
        let process = Process()
        let output = Pipe()
        let diagnostics = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["usage", "--json"]
        process.currentDirectoryURL = URL(fileURLWithPath: "/")
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = diagnostics
        var environment = ProcessInfo.processInfo.environment.filter {
            ["HOME", "PATH", "USER", "TMPDIR", "LANG"].contains($0.key)
        }
        environment["AGY_CLI_DISABLE_AUTO_UPDATE"] = "true"
        process.environment = environment

        var stdout = try Capture(output)
        var stderr = try Capture(diagnostics)
        do {
            try process.run()
        } catch {
            throw AntigravityError.launchFailed
        }
        defer {
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
            }
        }

        let deadline = ContinuousClock.now.advanced(by: timeout)
        while true {
            try Task.checkCancellation()
            guard ContinuousClock.now < deadline else { throw AntigravityError.timeout }
            let running = process.isRunning
            let readOutput = try stdout.readChunk()
            let readDiagnostics = try stderr.readChunk()
            if readOutput || readDiagnostics {
                continue
            }
            guard running else { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        guard process.terminationStatus == 0 else {
            let message = String(data: stderr.data, encoding: .utf8) ?? ""
            throw AntigravityError.classify(message) ?? AntigravityError.reported(in: stdout.data) ?? .failed
        }
        return stdout.data
    }

    /// A child can inherit the CLI's pipes. Never block on EOF after agy exits.
    private struct Capture {
        private let handle: FileHandle
        private(set) var data = Data()
        private var buffer = [UInt8](repeating: 0, count: 16384)

        init(_ pipe: Pipe) throws {
            handle = pipe.fileHandleForReading
            guard fcntl(handle.fileDescriptor, F_SETFL, O_NONBLOCK) != -1 else {
                throw AntigravityError.launchFailed
            }
        }

        mutating func readChunk() throws -> Bool {
            let count = read(handle.fileDescriptor, &buffer, buffer.count)
            if count < 0 {
                if errno == EINTR {
                    return true
                }
                guard errno == EAGAIN else { throw AntigravityError.failed }
                return false
            }
            guard count > 0 else { return false }
            guard data.count + count <= 1024 * 1024 else { throw AntigravityError.invalidReport }
            data.append(contentsOf: buffer.prefix(count))
            return true
        }
    }
}
