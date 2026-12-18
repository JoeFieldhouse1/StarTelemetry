import Foundation

/// One telemetry frame from the game, mapped into Swift types.
///
/// Mapping rules, applied everywhere in these models:
/// - A sub-frame or optional message the game didn't send is `nil`.
/// - An enum value of `UNSPECIFIED` (0) is `nil`. A value this build doesn't know is
///   `.unrecognized(rawValue)`, never the meaning of another case.
/// - Fields the SDK's field catalog marks as "zero means unknown" (names, ids, some
///   enums, the UEC balance) are `nil` when zero or empty.
public struct TelemetryFrame: Sendable, Equatable {
    /// Sequence number and game time. Always present.
    public var header: FrameHeader
    /// Game state, menu and mode. Always present.
    public var game: GameSnapshot
    /// Present while the player controls a vehicle.
    public var vehicle: VehicleSnapshot?
    /// Present while weapon controls are available.
    public var weapons: WeaponsSnapshot?
    /// Present while the player character exists.
    public var actor: ActorSnapshot?
    /// Events since the previous frame. Empty when there were none.
    public var events: [GameEventKind]
    /// Force feedback and haptics. Present when the game sends it.
    public var forceFeedback: ForceFeedbackSnapshot?
    /// Present while operating a manned turret.
    public var turret: TurretSnapshot?

    public init(
        header: FrameHeader,
        game: GameSnapshot,
        vehicle: VehicleSnapshot? = nil,
        weapons: WeaponsSnapshot? = nil,
        actor: ActorSnapshot? = nil,
        events: [GameEventKind] = [],
        forceFeedback: ForceFeedbackSnapshot? = nil,
        turret: TurretSnapshot? = nil
    ) {
        self.header = header
        self.game = game
        self.vehicle = vehicle
        self.weapons = weapons
        self.actor = actor
        self.events = events
        self.forceFeedback = forceFeedback
        self.turret = turret
    }
}

public struct FrameHeader: Sendable, Equatable {
    /// Increases by 1 per built frame and never resets while the game runs.
    /// A repeated value means the same frame was sent again.
    public var sequence: UInt64
    /// Server-synced game clock when the frame was built.
    public var gameTime: Date

    public init(sequence: UInt64, gameTime: Date) {
        self.sequence = sequence
        self.gameTime = gameTime
    }
}

/// A current value and its maximum.
public struct Gauge: Sendable, Equatable {
    public var current: Float
    public var max: Float

    /// `current / max`, or `nil` when `max` is zero.
    public var ratio: Float? { max > 0 ? current / max : nil }

    public init(current: Float, max: Float) {
        self.current = current
        self.max = max
    }
}

/// Whether a vehicle system is installed (`enabled`) and currently in effect (`active`).
public struct Availability: Sendable, Equatable {
    /// The system is installed and the pilot can toggle it.
    public var enabled: Bool
    /// The system is currently in effect.
    public var active: Bool

    public init(enabled: Bool, active: Bool) {
        self.enabled = enabled
        self.active = active
    }
}

/// A named place: a stable id and the localized name the player sees.
public struct LocationName: Sendable, Equatable, Hashable {
    public var id: String
    public var displayName: String

    public init(id: String, displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}
