/// The vehicle the player controls. Present only while piloting or driving.
public struct VehicleSnapshot: Sendable, Equatable {
    /// Localized display name, e.g. "RSI Aurora Mk I MR". `nil` when the game sent none.
    public var name: String?
    /// Internal class name, e.g. "RSI_Aurora_MR".
    public var className: String?
    /// Localized manufacturer. `nil` when the vehicle has none.
    public var manufacturer: String?
    public var type: VehicleType?
    public var lightsEnabled: Bool
    public var doors: Doors?
    public var annunciators: Annunciators?
    public var flight: Flight?
    public var power: Power?
    public var shields: Shields?
    /// Overall health over all items, 0…1 (1 = undamaged). `nil` when the game has no source.
    public var health: Float?
    public var masterMode: MasterMode?
    public var quantumTravel: QuantumTravel?

    public init(
        name: String? = nil, className: String? = nil, manufacturer: String? = nil,
        type: VehicleType? = nil, lightsEnabled: Bool = false, doors: Doors? = nil,
        annunciators: Annunciators? = nil, flight: Flight? = nil, power: Power? = nil,
        shields: Shields? = nil, health: Float? = nil, masterMode: MasterMode? = nil,
        quantumTravel: QuantumTravel? = nil
    ) {
        self.name = name
        self.className = className
        self.manufacturer = manufacturer
        self.type = type
        self.lightsEnabled = lightsEnabled
        self.doors = doors
        self.annunciators = annunciators
        self.flight = flight
        self.power = power
        self.shields = shields
        self.health = health
        self.masterMode = masterMode
        self.quantumTravel = quantumTravel
    }

    public struct Doors: Sendable, Equatable {
        public var open: DoorOpenState?
        public var lock: DoorLockState?
        public init(open: DoorOpenState? = nil, lock: DoorLockState? = nil) {
            self.open = open
            self.lock = lock
        }
    }

    /// The warning panel. `nil` entries mean the game sent UNSPECIFIED.
    public struct Annunciators: Sendable, Equatable {
        public var power: AnnunciatorState?
        public var weapons: AnnunciatorState?
        public var thrusters: AnnunciatorState?
        public var shields: AnnunciatorState?
        public var cooling: AnnunciatorState?
        public var quantumDrive: AnnunciatorState?
        public var radar: AnnunciatorState?
        public var proximity: AnnunciatorState?
        public var hit: AnnunciatorState?
        public var missile: AnnunciatorState?
        public init(
            power: AnnunciatorState? = nil, weapons: AnnunciatorState? = nil,
            thrusters: AnnunciatorState? = nil, shields: AnnunciatorState? = nil,
            cooling: AnnunciatorState? = nil, quantumDrive: AnnunciatorState? = nil,
            radar: AnnunciatorState? = nil, proximity: AnnunciatorState? = nil,
            hit: AnnunciatorState? = nil, missile: AnnunciatorState? = nil
        ) {
            self.power = power
            self.weapons = weapons
            self.thrusters = thrusters
            self.shields = shields
            self.cooling = cooling
            self.quantumDrive = quantumDrive
            self.radar = radar
            self.proximity = proximity
            self.hit = hit
            self.missile = missile
        }
    }

    public struct Flight: Sendable, Equatable {
        public var state: FlightState?
        public var settings: FlightSettings?
        public var instruments: Instruments?
        public init(state: FlightState? = nil, settings: FlightSettings? = nil, instruments: Instruments? = nil) {
            self.state = state
            self.settings = settings
            self.instruments = instruments
        }
    }

    public struct FlightState: Sendable, Equatable {
        public var isLanded: Bool
        public var gear: DeploymentState?
        public var vtol: DeploymentState?
        public var transformation: DeploymentState?
        public init(isLanded: Bool = false, gear: DeploymentState? = nil, vtol: DeploymentState? = nil, transformation: DeploymentState? = nil) {
            self.isLanded = isLanded
            self.gear = gear
            self.vtol = vtol
            self.transformation = transformation
        }
    }

    /// Pilot flight settings. For `Availability`, `enabled` = can be toggled, `active` = in effect.
    public struct FlightSettings: Sendable, Equatable {
        public var coupled: Availability?
        public var enhancedStickPrecision: Availability?
        public var gravityCompensation: Availability?
        public var gSafe: Availability?
        public var cruiseMode: Availability?
        public var spacebrakeEnablesBoost: Bool
        public var speedLimiter: Availability?
        public var proximityAssist: Availability?
        public var proximityAssistLanding: Availability?
        public var stability: Availability?
        public var ifcsCore: Availability?
        public var advancedHUDInSCM: Bool
        public var advancedHUDInNav: Bool
        public var advancedHUDLabels: Bool
        public var coursePrediction: Bool
        public var windCompensation: Availability?
        public var gSafeDisabledByBoost: Bool
        public var commandBehaviour: Availability?
        public var lightAmplification: Bool

        public init(
            coupled: Availability? = nil, enhancedStickPrecision: Availability? = nil,
            gravityCompensation: Availability? = nil, gSafe: Availability? = nil,
            cruiseMode: Availability? = nil, spacebrakeEnablesBoost: Bool = false,
            speedLimiter: Availability? = nil, proximityAssist: Availability? = nil,
            proximityAssistLanding: Availability? = nil, stability: Availability? = nil,
            ifcsCore: Availability? = nil, advancedHUDInSCM: Bool = false,
            advancedHUDInNav: Bool = false, advancedHUDLabels: Bool = false,
            coursePrediction: Bool = false, windCompensation: Availability? = nil,
            gSafeDisabledByBoost: Bool = false, commandBehaviour: Availability? = nil,
            lightAmplification: Bool = false
        ) {
            self.coupled = coupled
            self.enhancedStickPrecision = enhancedStickPrecision
            self.gravityCompensation = gravityCompensation
            self.gSafe = gSafe
            self.cruiseMode = cruiseMode
            self.spacebrakeEnablesBoost = spacebrakeEnablesBoost
            self.speedLimiter = speedLimiter
            self.proximityAssist = proximityAssist
            self.proximityAssistLanding = proximityAssistLanding
            self.stability = stability
            self.ifcsCore = ifcsCore
            self.advancedHUDInSCM = advancedHUDInSCM
            self.advancedHUDInNav = advancedHUDInNav
            self.advancedHUDLabels = advancedHUDLabels
            self.coursePrediction = coursePrediction
            self.windCompensation = windCompensation
            self.gSafeDisabledByBoost = gSafeDisabledByBoost
            self.commandBehaviour = commandBehaviour
            self.lightAmplification = lightAmplification
        }
    }

    public struct Instruments: Sendable, Equatable {
        /// Metres per second.
        public var speed: Float
        /// 0…1.
        public var hydrogenFuel: Float
        /// 0…1. `nil` when the vehicle has no quantum fuel capacity.
        public var quantumFuel: Float?
        /// Current and peak G. Peak resets with the `v_ifcs_reset_gmeter_max` action.
        public var gMeter: Gauge?
        public var boost: Boost?
        /// Metres above sea level. Only set near a planet.
        public var altitude: Float?
        /// Metres above the terrain directly below.
        public var radarAltitude: Float
        /// Metres per second; negative is descending.
        public var verticalSpeed: Float
        /// kg/m³.
        public var atmosphericDensity: Float
        /// Degrees, 0…360.
        public var heading: Float

        public init(
            speed: Float = 0, hydrogenFuel: Float = 0, quantumFuel: Float? = nil,
            gMeter: Gauge? = nil, boost: Boost? = nil, altitude: Float? = nil,
            radarAltitude: Float = 0, verticalSpeed: Float = 0,
            atmosphericDensity: Float = 0, heading: Float = 0
        ) {
            self.speed = speed
            self.hydrogenFuel = hydrogenFuel
            self.quantumFuel = quantumFuel
            self.gMeter = gMeter
            self.boost = boost
            self.altitude = altitude
            self.radarAltitude = radarAltitude
            self.verticalSpeed = verticalSpeed
            self.atmosphericDensity = atmosphericDensity
            self.heading = heading
        }
    }

    public struct Boost: Sendable, Equatable {
        public var engaged: Bool
        /// 0…1.
        public var output: Float
        /// 0…1.
        public var reserves: Float
        /// Below the critical threshold: boost disengages and can't restart until replenished.
        public var critical: Bool
        public init(engaged: Bool = false, output: Float = 0, reserves: Float = 0, critical: Bool = false) {
            self.engaged = engaged
            self.output = output
            self.reserves = reserves
            self.critical = critical
        }
    }

    public struct Power: Sendable, Equatable {
        public var powerplants: Bool
        public var engines: Bool
        public var weapons: Bool
        public var coolers: Bool
        public var lifeSupport: Bool
        public var gravityGenerators: Bool
        public var sensors: Bool
        public var shieldGenerators: Bool
        public var shieldEmitters: Bool
        public init(
            powerplants: Bool = false, engines: Bool = false, weapons: Bool = false,
            coolers: Bool = false, lifeSupport: Bool = false, gravityGenerators: Bool = false,
            sensors: Bool = false, shieldGenerators: Bool = false, shieldEmitters: Bool = false
        ) {
            self.powerplants = powerplants
            self.engines = engines
            self.weapons = weapons
            self.coolers = coolers
            self.lifeSupport = lifeSupport
            self.gravityGenerators = gravityGenerators
            self.sensors = sensors
            self.shieldGenerators = shieldGenerators
            self.shieldEmitters = shieldEmitters
        }
    }

    public struct Shields: Sendable, Equatable {
        /// Overall level, 0…1.
        public var level: Float
        /// Per-face health, 0…1, in face order Front, Back, Left, Right.
        /// 1 face = bubble, 2 = front/back, 4 = quadrant.
        public var faces: [Float]
        public init(level: Float = 0, faces: [Float] = []) {
            self.level = level
            self.faces = faces
        }
    }

    public struct MasterMode: Sendable, Equatable {
        public var mode: VehicleMasterMode?
        /// False while still spooling into `mode`.
        public var spooled: Bool
        public init(mode: VehicleMasterMode? = nil, spooled: Bool = false) {
            self.mode = mode
            self.spooled = spooled
        }
    }

    public struct QuantumTravel: Sendable, Equatable {
        public var state: QuantumTravelState?
        /// 0…1.
        public var spoolRatio: Float
        /// 0…1.
        public var calibrationRatio: Float
        /// Only while aligning or travelling to a visible named location.
        public var destination: LocationName?
        /// Seconds to arrival, only while travelling.
        public var etaSeconds: Float?
        /// Metres left along the path, only while travelling.
        public var remainingDistance: Double?
        public init(
            state: QuantumTravelState? = nil, spoolRatio: Float = 0, calibrationRatio: Float = 0,
            destination: LocationName? = nil, etaSeconds: Float? = nil, remainingDistance: Double? = nil
        ) {
            self.state = state
            self.spoolRatio = spoolRatio
            self.calibrationRatio = calibrationRatio
            self.destination = destination
            self.etaSeconds = etaSeconds
            self.remainingDistance = remainingDistance
        }
    }
}
