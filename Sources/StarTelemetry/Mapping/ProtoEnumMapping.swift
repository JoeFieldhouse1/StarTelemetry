import StarTelemetryProto

// Each init returns nil for UNSPECIFIED and .unrecognized(raw) for values newer than this build.

extension GameState {
    init?(_ p: Sc_Game_Telemetry_V1_GameState) {
        switch p {
        case .unspecified: return nil
        case .frontEnd: self = .frontEnd
        case .loading: self = .loading
        case .inGame: self = .inGame
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension GameEventKind {
    init?(_ p: Sc_Game_Telemetry_V1_GameEvent.GameEventType) {
        switch p {
        case .unspecified: return nil
        case .actorSpawn: self = .actorSpawn
        case .actorDead: self = .actorDead
        case .actorEnterSeat: self = .actorEnterSeat
        case .actorLeaveSeat: self = .actorLeaveSeat
        case .actorRespawn: self = .actorRespawn
        case .actorDowned: self = .actorDowned
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension VehicleType {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleType) {
        switch p {
        case .unspecified: return nil
        case .spaceship: self = .spaceship
        case .ground: self = .ground
        case .gravlev: self = .gravlev
        case .boat: self = .boat
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension VehicleMasterMode {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleMasterMode) {
        switch p {
        case .unspecified: return nil
        case .navigation: self = .navigation
        case .scm: self = .scm
        case .stealth: self = .stealth
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension DeploymentState {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleComponentDeploymentState) {
        switch p {
        case .unspecified: return nil
        case .retracted: self = .retracted
        case .deploying: self = .deploying
        case .deployed: self = .deployed
        case .retracting: self = .retracting
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension DoorOpenState {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleDoorState.DoorOpenState) {
        switch p {
        case .unspecified: return nil
        case .opened: self = .opened
        case .closed: self = .closed
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension DoorLockState {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleDoorState.DoorLockState) {
        switch p {
        case .unspecified: return nil
        case .unlocked: self = .unlocked
        case .locked: self = .locked
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension AnnunciatorState {
    init?(_ p: Sc_Game_Telemetry_V1_VehicleAnnunciator.AnnunciatorState) {
        switch p {
        case .unspecified: return nil
        case .nominal: self = .nominal
        case .off: self = .off
        case .minorFlashing: self = .minorFlashing
        case .minorOn: self = .minorOn
        case .majorFlashing: self = .majorFlashing
        case .majorOn: self = .majorOn
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension QuantumTravelState {
    init?(_ p: Sc_Game_Telemetry_V1_QuantumTravelState) {
        switch p {
        case .unspecified: return nil
        case .off: self = .off
        case .idle: self = .idle
        case .aligning: self = .aligning
        case .traveling: self = .traveling
        case .cooldown: self = .cooldown
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension CountermeasureType {
    init?(_ p: Sc_Game_Telemetry_V1_Countermeasures.CountermeasureType) {
        switch p {
        case .unspecified: return nil
        case .decoy: self = .decoy
        case .noise: self = .noise
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension LocomotionState {
    init?(_ p: Sc_Game_Telemetry_V1_ActorLocomotionState) {
        switch p {
        case .unspecified: return nil
        case .onFoot: self = .onFoot
        case .eva: self = .eva
        case .seated: self = .seated
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension CrewRole {
    init?(_ p: Sc_Game_Telemetry_V1_ActorCrewRole) {
        switch p {
        case .unspecified: return nil
        case .pilot: self = .pilot
        case .gunner: self = .gunner
        case .crew: self = .crew
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension OperatorMode {
    init?(_ p: Sc_Game_Telemetry_V1_ActorOperatorMode) {
        switch p {
        case .unspecified: return nil
        case .inactive: self = .inactive
        case .flight: self = .flight
        case .combat: self = .combat
        case .turret: self = .turret
        case .missile: self = .missile
        case .scanning: self = .scanning
        case .mining: self = .mining
        case .quantumNavigation: self = .quantumNavigation
        case .refuel: self = .refuel
        case .salvage: self = .salvage
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}

extension TriggerStatus {
    init(_ p: Sc_Game_Telemetry_V1_TriggerGameActionStatus) {
        switch p {
        case .unspecified: self = .unrecognized(0)
        case .ok: self = .ok
        case .unknownAction: self = .unknownAction
        case .mapInactive: self = .mapInactive
        case .rateLimited: self = .rateLimited
        case .failed: self = .failed
        case .holdNotAllowed: self = .holdNotAllowed
        case .filtered: self = .filtered
        case .UNRECOGNIZED(let raw): self = .unrecognized(raw)
        }
    }
}
