// Swift versions of the telemetry enums.
//
// UNSPECIFIED (0) is never a case: the model holds `nil` instead. A raw value that this
// build doesn't know (a newer game patch) becomes `.unrecognized(rawValue)`.

public enum GameState: Sendable, Equatable, Hashable {
    /// Main menu, or no game session running.
    case frontEnd
    /// Loading screen or level load.
    case loading
    /// Level loaded and running.
    case inGame
    case unrecognized(Int)
}

public enum GameEventKind: Sendable, Equatable, Hashable {
    case actorSpawn
    case actorDead
    case actorEnterSeat
    case actorLeaveSeat
    case actorRespawn
    case actorDowned
    case unrecognized(Int)
}

public enum VehicleType: Sendable, Equatable, Hashable {
    case spaceship
    case ground
    case gravlev
    case boat
    case unrecognized(Int)
}

public enum VehicleMasterMode: Sendable, Equatable, Hashable {
    case navigation
    case scm
    case stealth
    case unrecognized(Int)
}

public enum DeploymentState: Sendable, Equatable, Hashable {
    case retracted
    case deploying
    case deployed
    case retracting
    case unrecognized(Int)
}

public enum DoorOpenState: Sendable, Equatable, Hashable {
    case opened
    case closed
    case unrecognized(Int)
}

public enum DoorLockState: Sendable, Equatable, Hashable {
    case unlocked
    case locked
    case unrecognized(Int)
}

public enum AnnunciatorState: Sendable, Equatable, Hashable {
    case nominal
    case off
    case minorFlashing
    case minorOn
    case majorFlashing
    case majorOn
    case unrecognized(Int)
}

public enum QuantumTravelState: Sendable, Equatable, Hashable {
    case off
    case idle
    case aligning
    case traveling
    case cooldown
    case unrecognized(Int)
}

public enum CountermeasureType: Sendable, Equatable, Hashable {
    /// Flares, against infrared-guided missiles.
    case decoy
    /// Chaff, against radar-guided missiles.
    case noise
    case unrecognized(Int)
}

public enum LocomotionState: Sendable, Equatable, Hashable {
    case onFoot
    case eva
    case seated
    case unrecognized(Int)
}

public enum CrewRole: Sendable, Equatable, Hashable {
    case pilot
    case gunner
    case crew
    case unrecognized(Int)
}

public enum OperatorMode: Sendable, Equatable, Hashable {
    case inactive
    case flight
    case combat
    case turret
    case missile
    case scanning
    case mining
    case quantumNavigation
    case refuel
    case salvage
    case unrecognized(Int)
}
