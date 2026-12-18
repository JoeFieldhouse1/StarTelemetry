import StarTelemetryProto

/// Something the app receives from a telemetry source.
public enum TelemetryUpdate: Sendable {
    case status(ConnectionStatus)
    /// The actions the game allows, fetched when each session starts. Empty when none.
    case actions([TriggerableAction])
    /// A frame, mapped. `raw` is the unmodified proto, for recording or inspection.
    case frame(TelemetryFrame, raw: Sc_Game_Telemetry_V1_TelemetryStreamResponse)
}

/// A live game connection or a recorded session. `TelemetryStore` works with either.
public protocol TelemetrySource: Sendable {
    /// Starts the source. Each call returns a new stream; the source stops when the
    /// stream's consumer stops iterating (or its task is cancelled).
    func updates() -> AsyncStream<TelemetryUpdate>

    /// Sends a game action. Call only in response to deliberate player input.
    /// - Parameter holdFor: press and release after this long (≤ 10 s). Only for holdable actions.
    func trigger(_ actionName: String, holdFor: Duration?) async throws(TelemetryError) -> TriggerResult
}
