/// Reconnect delays, matching the SDK's Rust client (sc-telemetry-client/src/backoff.rs):
/// 1 s doubling to 30 s, ±20 % jitter, so consecutive attempts never overlap.
public enum Backoff {
    public static let minimum: Duration = .seconds(1)
    public static let maximum: Duration = .seconds(30)
    public static let jitter = 0.2
    /// The game throttles every call for up to a second after a burst of wrong passphrases.
    public static let authRetryGap: Duration = .seconds(1)

    /// The un-jittered delay before attempt `attempt` (0-based).
    public static func base(attempt: Int) -> Duration {
        let doublings = min(max(attempt, 0), 30)
        let seconds = min(Double(1 << doublings), 30)
        return .milliseconds(Int64(seconds * 1000))
    }

    /// `base` scaled by a factor in 1 ± `jitter`. `unit` is a sample from 0…1.
    public static func delay(attempt: Int, unit: Double = Double.random(in: 0..<1)) -> Duration {
        let clamped = min(max(unit, 0), 1)
        let scale = 1 - jitter + 2 * jitter * clamped
        return base(attempt: attempt) * scale
    }
}
