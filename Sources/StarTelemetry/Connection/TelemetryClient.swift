import GRPCCore
import GRPCNIOTransportHTTP2
import GRPCProtobuf
import StarTelemetryProto

/// A live connection to the game's telemetry service.
///
/// Behaviour follows the SDK's Rust client:
/// - Each session fetches the action list, then streams frames.
/// - After a session ends it redials with backoff (1 s doubling to 30 s, ±20 % jitter). The
///   backoff resets after a session that lasted at least a second.
/// - When the game rejects the passphrase (UNAUTHENTICATED) the client stops for good and
///   reports `.unauthenticated`. Ask the player for the current passphrase and create a new
///   client with `afterRejection: true`.
/// - After RESOURCE_EXHAUSTED it waits at least a second, the game's throttle window.
///
/// Use one `updates()` stream at a time per client.
public final class TelemetryClient: TelemetrySource {
    public let endpoint: TelemetryEndpoint
    private let passphrase: Passphrase
    private let afterRejection: Bool
    private let active = ActiveSession()
    private let wake: AsyncStream<Void>
    private let wakeContinuation: AsyncStream<Void>.Continuation

    /// - Parameter afterRejection: set when the game rejected the previous passphrase; the
    ///   client then waits a second before its first call, so it doesn't hit the throttle.
    public init(endpoint: TelemetryEndpoint, passphrase: Passphrase, afterRejection: Bool = false) {
        self.endpoint = endpoint
        self.passphrase = passphrase
        self.afterRejection = afterRejection
        (wake, wakeContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    deinit {
        wakeContinuation.finish()
    }

    public func updates() -> AsyncStream<TelemetryUpdate> {
        AsyncStream(bufferingPolicy: .bufferingNewest(256)) { continuation in
            let task = Task { [self] in
                await run(continuation)
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Skips the current backoff and redials now. During a live session, redials as soon as
    /// it ends. Has no effect after `.unauthenticated`.
    public func reconnectNow() {
        wakeContinuation.yield()
    }

    public func trigger(_ actionName: String, holdFor: Duration? = nil) async throws(TelemetryError) -> TriggerResult {
        var request = Sc_Game_Telemetry_V1_TriggerGameActionRequest()
        request.actionName = actionName
        if let holdFor {
            request.holdMs = UInt32(clamping: min(holdFor, ActionHold.maximum).wholeMilliseconds)
        }
        guard let send = await active.trigger else { throw .notConnected }
        do {
            let response = try await send(request)
            return TriggerResult(status: TriggerStatus(response.status), message: response.message)
        } catch let error as RPCError {
            throw TelemetryError(error)
        } catch {
            throw .rpc(code: "unknown", message: String(describing: error))
        }
    }

    // MARK: - Run loop

    private typealias Updates = AsyncStream<TelemetryUpdate>.Continuation

    private func run(_ out: Updates) async {
        var attempt = 0
        if afterRejection {
            try? await Task.sleep(for: Backoff.authRetryGap)
        }
        while !Task.isCancelled {
            out.yield(.status(.connecting))
            let started = ContinuousClock.now
            var lastError: String?
            var minimumDelay: Duration = .zero

            do {
                try await session(out)
                out.yield(.status(.disconnected(lastError: nil)))
            } catch .unauthenticated {
                await endSession(out)
                out.yield(.status(.unauthenticated))
                return
            } catch {
                if Task.isCancelled { break }
                lastError = error.description
                if error == .throttled { minimumDelay = Backoff.authRetryGap }
                out.yield(.status(.disconnected(lastError: lastError)))
            }
            await endSession(out)
            if Task.isCancelled { break }

            if ContinuousClock.now - started >= Backoff.minimum { attempt = 0 }
            let delay = max(Backoff.delay(attempt: attempt), minimumDelay)
            attempt += 1
            out.yield(.status(.waitingToRetry(after: delay, lastError: lastError)))
            if await pause(for: delay) { attempt = 0 }
        }
        await endSession(out)
        out.yield(.status(.idle))
    }

    private func endSession(_ out: Updates) async {
        if await active.clear() {
            out.yield(.actions([]))
        }
    }

    /// Sleeps for `delay`, or until `reconnectNow()`. Returns true if woken early.
    private func pause(for delay: Duration) async -> Bool {
        await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                try? await Task.sleep(for: delay)
                return false
            }
            group.addTask { [wake] in
                for await _ in wake { return true }
                return false
            }
            let woken = await group.next() ?? false
            group.cancelAll()
            return woken
        }
    }

    private func session(_ out: Updates) async throws(TelemetryError) {
        let metadata: Metadata = {
            var metadata = Metadata()
            metadata.addString(passphrase.authorizationValue, forKey: "authorization")
            return metadata
        }()
        let probeOptions: CallOptions = {
            var options = CallOptions.defaults
            options.timeout = .seconds(5)
            return options
        }()

        do {
            try await withGRPCClient(
                transport: .http2NIOPosix(
                    target: .dns(host: endpoint.host, port: endpoint.port),
                    transportSecurity: .plaintext
                )
            ) { grpc in
                let service = Sc_Game_Telemetry_V1_GameTelemetryService.Client(wrapping: grpc)

                let list = try await service.listTriggerableActions(
                    Sc_Game_Telemetry_V1_ListTriggerableActionsRequest(),
                    metadata: metadata,
                    options: probeOptions
                )
                let actions = list.actions.map {
                    TriggerableAction(name: $0.actionName, category: $0.category, holdable: $0.holdable)
                }

                await self.active.set { request in
                    try await service.triggerGameAction(request, metadata: metadata, options: probeOptions)
                }
                out.yield(.actions(actions))
                out.yield(.status(.connected))

                try await service.telemetryStream(
                    Sc_Game_Telemetry_V1_TelemetryStreamRequest(),
                    metadata: metadata
                ) { response in
                    for try await message in response.messages {
                        out.yield(.frame(TelemetryFrame(message), raw: message))
                    }
                }
            }
        } catch let error as RPCError {
            throw TelemetryError(error)
        } catch is CancellationError {
            throw .rpc(code: "cancelled", message: "Cancelled")
        } catch {
            throw .unavailable(String(describing: error))
        }
    }
}

/// The trigger function of the live session, if any.
private actor ActiveSession {
    typealias Send = @Sendable (Sc_Game_Telemetry_V1_TriggerGameActionRequest) async throws
        -> Sc_Game_Telemetry_V1_TriggerGameActionResponse

    private(set) var trigger: Send?

    func set(_ send: @escaping Send) {
        trigger = send
    }

    /// Returns whether there was a session to clear.
    func clear() -> Bool {
        defer { trigger = nil }
        return trigger != nil
    }
}

extension TelemetryError {
    init(_ error: RPCError) {
        switch error.code {
        case .unauthenticated: self = .unauthenticated
        case .resourceExhausted: self = .throttled
        case .unavailable: self = .unavailable(error.message)
        case .permissionDenied, .failedPrecondition: self = .permissionDenied(error.message)
        default: self = .rpc(code: String(describing: error.code), message: error.message)
        }
    }
}

extension Duration {
    var wholeMilliseconds: Int64 {
        let (seconds, attoseconds) = components
        return seconds * 1000 + attoseconds / 1_000_000_000_000_000
    }
}
