/// The state of the connection to the game.
public enum ConnectionStatus: Sendable, Equatable {
    /// Not connected. `lastError` describes why the last session ended, if it failed.
    case disconnected(lastError: String?)
    /// Dialling the game.
    case connecting
    /// Streaming frames.
    case connected
    /// Waiting before the next attempt.
    case waitingToRetry(after: Duration, lastError: String?)
    /// The game refused the passphrase. The client stops: get a new passphrase from the
    /// player and start a new client. Retrying the same one only feeds the game's throttle.
    case unauthenticated

    public static let idle = ConnectionStatus.disconnected(lastError: nil)

    public var isConnected: Bool { self == .connected }
}

/// Why a session ended.
public enum TelemetryError: Error, Sendable, Equatable, CustomStringConvertible {
    /// UNAUTHENTICATED: wrong or missing passphrase, or the player regenerated it.
    case unauthenticated
    /// RESOURCE_EXHAUSTED: throttled after a burst of wrong passphrases.
    case throttled
    /// UNAVAILABLE: the game isn't reachable (not running, telemetry off, Local Services
    /// Access not External, firewall), or it has no passphrase yet. gRPC reports all of
    /// these with the same code, so the client retries with backoff.
    case unavailable(String)
    /// Actions are turned off in the game, or the call isn't allowed right now.
    case permissionDenied(String)
    /// Any other gRPC failure.
    case rpc(code: String, message: String)
    /// Not connected.
    case notConnected

    public var description: String {
        switch self {
        case .unauthenticated: Passphrase.rejectionHint
        case .throttled: "The game is throttling calls after wrong passphrases. Retrying shortly."
        case .unavailable(let message): "Unavailable: \(message)"
        case .permissionDenied(let message): "Not allowed: \(message)"
        case .rpc(let code, let message): "\(code): \(message)"
        case .notConnected: "Not connected to the game."
        }
    }
}
