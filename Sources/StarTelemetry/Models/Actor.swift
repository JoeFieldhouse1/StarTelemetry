import Foundation

/// The player character. Present while a local player exists.
public struct ActorSnapshot: Sendable, Equatable {
    public var vitals: Vitals?
    public var state: State?
    public var environment: Environment?

    public init(vitals: Vitals? = nil, state: State? = nil, environment: Environment? = nil) {
        self.vitals = vitals
        self.state = state
        self.environment = environment
    }

    public struct Vitals: Sendable, Equatable {
        public var health: Gauge?
        /// Blood oxygen saturation.
        public var oxygen: Gauge?
        public var hunger: Gauge?
        public var thirst: Gauge?
        /// Core body temperature, °C.
        public var bodyTemperature: Gauge?
        /// Beats per minute.
        public var heartRate: Float
        /// Local gravity in G (1 = Earth).
        public var gravity: Float
        /// Surrounding pressure in atmospheres.
        public var pressure: Float
        /// 0 sober, 1 mildly intoxicated, 2 intoxicated, 3 overdosed.
        public var intoxicationLevel: Int

        public init(
            health: Gauge? = nil, oxygen: Gauge? = nil, hunger: Gauge? = nil, thirst: Gauge? = nil,
            bodyTemperature: Gauge? = nil, heartRate: Float = 0, gravity: Float = 0,
            pressure: Float = 0, intoxicationLevel: Int = 0
        ) {
            self.health = health
            self.oxygen = oxygen
            self.hunger = hunger
            self.thirst = thirst
            self.bodyTemperature = bodyTemperature
            self.heartRate = heartRate
            self.gravity = gravity
            self.pressure = pressure
            self.intoxicationLevel = intoxicationLevel
        }
    }

    public struct State: Sendable, Equatable {
        public var locomotion: LocomotionState?
        /// Only when seated.
        public var crewRole: CrewRole?
        /// Only when seated.
        public var seatName: String?
        /// UEC balance. `nil` when the game sent zero, which the SDK treats as unknown.
        public var uecBalance: Int64?
        /// Only when seated.
        public var operatorMode: OperatorMode?
        public var location: Location?
        /// The tracked contract as this frame carries it. Details arrive only once per
        /// revision: use `TelemetryStore.contract` (or `ContractTracker`) for the kept copy.
        public var trackedContract: TrackedContractFrame?
        /// CrimeStat in the current jurisdiction. 0 when none.
        public var crimeStat: UInt32
        /// Player handle. `nil` until the server sends it.
        public var playerName: String?

        public init(
            locomotion: LocomotionState? = nil, crewRole: CrewRole? = nil, seatName: String? = nil,
            uecBalance: Int64? = nil, operatorMode: OperatorMode? = nil, location: Location? = nil,
            trackedContract: TrackedContractFrame? = nil, crimeStat: UInt32 = 0, playerName: String? = nil
        ) {
            self.locomotion = locomotion
            self.crewRole = crewRole
            self.seatName = seatName
            self.uecBalance = uecBalance
            self.operatorMode = operatorMode
            self.location = location
            self.trackedContract = trackedContract
            self.crimeStat = crimeStat
            self.playerName = playerName
        }
    }

    public struct Location: Sendable, Equatable {
        /// Outermost first: system, planet, moon, then the local location.
        public var hierarchy: [LocationName]
        /// The law jurisdiction. `nil` outside any jurisdiction.
        public var jurisdiction: LocationName?
        public var armisticeZone: Bool

        /// The star system, if known.
        public var system: LocationName? { hierarchy.first }
        /// The most local named place, if known.
        public var local: LocationName? { hierarchy.last }

        public init(hierarchy: [LocationName] = [], jurisdiction: LocationName? = nil, armisticeZone: Bool = false) {
            self.hierarchy = hierarchy
            self.jurisdiction = jurisdiction
            self.armisticeZone = armisticeZone
        }
    }

    public struct Environment: Sendable, Equatable {
        /// Apparent temperature outside the suit, °C.
        public var externalTemperature: Float
        public var ambientRadiationRate: Float
        public var breathableAtmosphere: Bool

        public init(externalTemperature: Float = 0, ambientRadiationRate: Float = 0, breathableAtmosphere: Bool = false) {
            self.externalTemperature = externalTemperature
            self.ambientRadiationRate = ambientRadiationRate
            self.breathableAtmosphere = breathableAtmosphere
        }
    }
}

/// The tracked contract exactly as one frame carries it.
public struct TrackedContractFrame: Sendable, Equatable {
    /// Changes whenever any detail changes.
    public var revision: UInt32
    /// Sent once per revision, in its first frame or shortly after. Otherwise `nil`.
    public var details: ContractDetails?

    public init(revision: UInt32, details: ContractDetails? = nil) {
        self.revision = revision
        self.details = details
    }
}

public struct ContractDetails: Sendable, Equatable {
    /// Stable across accepts of the same contract. `nil` when the contract has none.
    public var contractID: String?
    public var title: String
    /// `nil` when the contract has no giver.
    public var giverName: String?
    /// The top objective of the HUD list. `nil` while none is visible.
    public var currentObjective: String?
    public var objectivesCompleted: UInt32
    public var objectivesTotal: UInt32
    /// When the contract times out. `nil` when there's no time limit.
    public var endsAt: Date?

    public init(
        contractID: String? = nil, title: String = "", giverName: String? = nil,
        currentObjective: String? = nil, objectivesCompleted: UInt32 = 0,
        objectivesTotal: UInt32 = 0, endsAt: Date? = nil
    ) {
        self.contractID = contractID
        self.title = title
        self.giverName = giverName
        self.currentObjective = currentObjective
        self.objectivesCompleted = objectivesCompleted
        self.objectivesTotal = objectivesTotal
        self.endsAt = endsAt
    }
}
