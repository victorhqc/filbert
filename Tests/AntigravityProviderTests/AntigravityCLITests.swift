@testable import AntigravityProvider
import Core
import Foundation
import XCTest

final class AntigravityCLITests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func executable(_ script: String) throws -> String {
        let url = directory.appendingPathComponent("fake agy")
        try "#!/bin/sh\n\(script)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url.path
    }

    func testChecksQuotaWithoutAPromptAndDrainsBothPipes() async throws {
        let path = try executable("""
        [ "$#" = 2 ] && [ "$1" = usage ] && [ "$2" = --json ] || exit 2
        [ "$PWD" = / ] || exit 3
        if read -r line; then exit 4; fi
        [ "$AGY_CLI_DISABLE_AUTO_UPDATE" = true ] || exit 5
        /bin/dd if=/dev/zero bs=1024 count=128 >&2 2>/dev/null
        printf '{"status":"SUCCESS"}'
        """)
        let data = try await AntigravityCLI().usage(at: path)
        XCTAssertEqual(data, Data(#"{"status":"SUCCESS"}"#.utf8))
    }

    func testOverlappingChecksShareOneCLIAndAcceptAnUpdateNotice() async throws {
        let fixture = try XCTUnwrap(Bundle.module.url(forResource: "usage", withExtension: "json"))
        let calls = directory.appendingPathComponent("calls")
        let path = try executable("""
        echo called >> '\(calls.path)'
        /bin/sleep 0.2
        echo 'A new version of agy is available.'
        /bin/cat '\(fixture.path)'
        """)
        let provider = AntigravityProvider(locate: { path })
        let override = try XCTUnwrap(URL(string: "https://unused.invalid"))
        async let first = provider.fetchQuota(auth: .apiKeyFree, baseURL: override)
        async let second = provider.fetchQuota(auth: .apiKeyFree, baseURL: override)
        let results = try await (first, second)
        XCTAssertEqual(results.0.lastUpdated, results.1.lastUpdated)
        XCTAssertEqual(results.0.lines.count, 3)
        XCTAssertEqual(try String(contentsOf: calls), "called\n")
    }

    func testCancellationStopsRunningCLI() async throws {
        let pid = directory.appendingPathComponent("pid")
        let path = try executable("echo $$ > '\(pid.path)'\nexec /bin/sleep 10")
        let provider = AntigravityProvider(locate: { path })
        let task = Task {
            try await provider.fetchQuota(auth: .apiKeyFree, baseURL: AntigravityProvider.baseURL)
        }
        defer { task.cancel() }
        for _ in 0 ..< 100 {
            if FileManager.default.fileExists(atPath: pid.path) {
                break
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        let processID = try XCTUnwrap(Int32(String(contentsOf: pid).trimmingCharacters(in: .whitespacesAndNewlines)))
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {}
        for _ in 0 ..< 100 {
            if kill(processID, 0) == -1 {
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("Cancelled CLI was left running")
    }

    func testRejectsOversizedOutput() async throws {
        let path = try executable("/bin/dd if=/dev/zero bs=1024 count=1100 2>/dev/null")
        do {
            _ = try await AntigravityCLI().usage(at: path)
            XCTFail("Expected output limit")
        } catch {
            XCTAssertEqual(error as? AntigravityError, .invalidReport)
        }
    }

    func testSignedOutAndOtherFailuresNeverExposeDiagnosticsOrAcceptPartialOutput() async throws {
        let cases: [(String, AntigravityError)] = [
            ("Error: Please sign in to view account usage. Launch the CLI without arguments to sign in.", .signedOut),
            (#"Error: unexpected argument "usage"."#, .unsupported),
            ("Usage not available with a Gemini API key", .apiKey),
            ("HTTP 429: Too many requests", .rateLimited),
            ("network unreachable", .network),
            ("unexpected failure", .failed),
        ]
        for (message, expected) in cases {
            let output = expected == .signedOut ? "" : """
            echo '{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[]}}}'
            """
            let path = try executable("""
            \(output)
            echo '\(message) private@example.invalid' >&2
            exit 1
            """)
            let provider = AntigravityProvider(locate: { path })
            do {
                _ = try await provider.fetchQuota(auth: .apiKeyFree, baseURL: AntigravityProvider.baseURL)
                XCTFail("Expected failure")
            } catch {
                XCTAssertEqual(error as? AntigravityError, expected)
                XCTAssertFalse(error.localizedDescription.contains("private@example.invalid"))
                XCTAssertFalse(expected.diagnosticCode.contains(message))
            }
        }
    }

    func testTimeoutStopsAHungCLI() async throws {
        let path = try executable("exec /bin/sleep 10")
        let start = ContinuousClock.now
        do {
            _ = try await AntigravityCLI(timeout: .milliseconds(150)).usage(at: path)
            XCTFail("Expected timeout")
        } catch {
            XCTAssertEqual(error as? AntigravityError, .timeout)
        }
        XCTAssertLessThan(start.duration(to: .now), .seconds(3))
    }
}
