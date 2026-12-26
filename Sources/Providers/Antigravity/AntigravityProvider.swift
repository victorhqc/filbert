import Core
import Foundation

public struct AntigravityProvider: AIProvider {
    public static let providerId = "antigravity"
    public static let providerName = "Google Antigravity"
    public static let providerGlyph = ProviderGlyph.asset(name: "ProviderGlyph", bundle: .module)
    public static let authShape: ProviderAuth.Shape = .apiKeyFree
    public static let baseURL = URL(string: "https://antigravity.google")!
    public static let refreshCharacteristics = ProviderRefreshCharacteristics(
        costEvidence: .documentedNonConsumption,
        minimumInterval: AntigravityFetchCoordinator.initialDelay
    )

    public static var providerDescription: String {
        String(displayLocalized: "Monitor Antigravity CLI model quotas", bundle: .module)
    }

    public static var setupHelp: ProviderSetupHelp? {
        ProviderSetupHelp(
            linkLabel: String(displayLocalized: "Install Antigravity CLI", bundle: .module),
            url: URL(string: "https://antigravity.google/docs/install/?tab=cli")!
        )
    }

    private let locate: @Sendable () -> String?
    private let coordinator: AntigravityFetchCoordinator
    private let usage: @Sendable (String) async throws -> Data
    public var retryGate: ProviderRetryGate? {
        coordinator.gate
    }

    public init() {
        self.init(locate: {
            Self.locate(home: NSHomeDirectory(), path: ProcessInfo.processInfo.environment["PATH"] ?? "") {
                FileManager.default.isExecutableFile(atPath: $0)
                    && (try? URL(fileURLWithPath: $0).resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false
            }
        })
    }

    init(
        locate: @escaping @Sendable () -> String?,
        usage: @escaping @Sendable (String) async throws -> Data = { try await AntigravityCLI().usage(at: $0) },
        gate: ProviderRetryGate = ProviderRetryGate()
    ) {
        self.locate = locate
        self.usage = usage
        coordinator = AntigravityFetchCoordinator(gate: gate)
    }

    static func locate(home: String, path: String, isExecutable: (String) -> Bool) -> String? {
        let directories = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"]
            + path.split(separator: ":").filter { $0.hasPrefix("/") }.map(String.init)
        return directories.map { ($0 as NSString).appendingPathComponent("agy") }.first(where: isExecutable)
    }

    public func isConfigured() -> Bool {
        locate() != nil
    }

    public func currentSetupState() async -> ProviderState? {
        guard !isConfigured() else { return nil }
        return .setup(DisplayText { String(displayLocalized: "Install Antigravity CLI", bundle: .module) })
    }

    public func fetchQuota(auth: ProviderAuth, baseURL _: URL) async throws -> ProviderQuota {
        guard case .apiKeyFree = auth, let path = locate() else { throw AntigravityError.launchFailed }
        return try await coordinator.fetch {
            let data = try await usage(path)
            return try AntigravityReport.quota(from: data)
        }
    }
}

private actor AntigravityFetchCoordinator {
    let gate: ProviderRetryGate
    static let initialDelay: TimeInterval = 300
    private var retryDelay = initialDelay
    private var pending: [UUID: CheckedContinuation<ProviderQuota, Error>] = [:]
    private var task: Task<Void, Never>?

    init(gate: ProviderRetryGate) {
        self.gate = gate
    }

    func fetch(_ operation: @escaping @Sendable () async throws -> ProviderQuota) async throws -> ProviderQuota {
        guard gate.remaining == 0 else { throw AntigravityError.rateLimited }
        let id = UUID()
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                pending[id] = continuation
                guard task == nil else { return }
                task = Task {
                    do {
                        let quota = try await operation()
                        finish(.success(quota))
                    } catch {
                        finish(.failure(error))
                    }
                }
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
    }

    private func finish(_ result: Result<ProviderQuota, Error>) {
        guard !Task.isCancelled else { return }
        switch result {
        case .success:
            retryDelay = Self.initialDelay
        case .failure(AntigravityError.rateLimited):
            gate.record(retryAfter: retryDelay)
            retryDelay = min(retryDelay * 2, 3600)
        case .failure:
            break
        }
        for waiter in pending.values {
            waiter.resume(with: result)
        }
        pending.removeAll()
        task = nil
    }

    private func cancel(_ id: UUID) {
        pending.removeValue(forKey: id)?.resume(throwing: CancellationError())
        if pending.isEmpty {
            task?.cancel()
            task = nil
        }
    }
}
