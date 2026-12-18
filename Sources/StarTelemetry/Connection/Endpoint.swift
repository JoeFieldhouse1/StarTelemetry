import Foundation

/// Where the game's telemetry service listens.
///
/// The game listens on port 2942. To reach it from an iPhone or iPad, set
/// Options > Comms, FOIP, VR & Head Tracking > Local Services Access to External in the game,
/// and use the gaming PC's local IP address as `host`.
public struct TelemetryEndpoint: Sendable, Hashable, CustomStringConvertible {
    public static let defaultPort = 2942

    public var host: String
    public var port: Int

    public init(host: String, port: Int = TelemetryEndpoint.defaultPort) {
        self.host = host
        self.port = port
    }

    /// Parses "host" or "host:port".
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if let colon = trimmed.lastIndex(of: ":"), !trimmed.hasPrefix("[") {
            let host = String(trimmed[..<colon])
            guard !host.isEmpty, let port = Int(trimmed[trimmed.index(after: colon)...]),
                  (1...65535).contains(port) else { return nil }
            self.init(host: host, port: port)
        } else {
            self.init(host: trimmed)
        }
    }

    public var description: String { "\(host):\(port)" }
}
