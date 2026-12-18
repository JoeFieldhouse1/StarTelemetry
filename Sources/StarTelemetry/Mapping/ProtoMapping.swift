import Foundation
import StarTelemetryProto

// Proto → model mapping. This is the only file (with ProtoEnumMapping.swift) that needs to
// change when a game patch changes the schema.

typealias PBFrame = Sc_Game_Telemetry_V1_TelemetryStreamResponse

@inline(__always)
func nonEmpty(_ string: String) -> String? {
    string.isEmpty ? nil : string
}

@inline(__always)
func date(unixMilliseconds ms: Int64) -> Date {
    Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
}

extension TelemetryFrame {
    /// Maps a raw frame from the game.
    public init(_ proto: Sc_Game_Telemetry_V1_TelemetryStreamResponse) {
        self.init(
            header: FrameHeader(
                sequence: proto.header.sequence,
                gameTime: date(unixMilliseconds: proto.header.gameTimeUnixMs)
            ),
            game: GameSnapshot(proto.game),
            vehicle: proto.hasVehicle && proto.vehicle.hasState ? VehicleSnapshot(proto.vehicle.state) : nil,
            weapons: proto.hasWeapons ? WeaponsSnapshot(proto.weapons) : nil,
            actor: proto.hasActor ? ActorSnapshot(proto.actor) : nil,
            events: proto.hasEvents ? proto.events.events.compactMap { GameEventKind($0.type) } : [],
            forceFeedback: proto.hasForceFeedback ? ForceFeedbackSnapshot(proto.forceFeedback) : nil,
            turret: proto.hasTurret ? TurretSnapshot(lightAmplification: proto.turret.lightAmplification) : nil
        )
    }
}

// MARK: - Shared

extension Gauge {
    init(_ p: Sc_Game_Telemetry_V1_Gauge) {
        self.init(current: p.current, max: p.max)
    }
}

extension Availability {
    init(_ p: Sc_Game_Telemetry_V1_Availability) {
        self.init(enabled: p.enabled, active: p.active)
    }
}

extension LocationName {
    /// `nil` when both the id and the display name are empty.
    init?(_ p: Sc_Game_Telemetry_V1_LocationName) {
        guard !p.id.isEmpty || !p.displayName.isEmpty else { return nil }
        self.init(id: p.id, displayName: p.displayName)
    }
}

// MARK: - Game

extension GameSnapshot {
    init(_ p: Sc_Game_Telemetry_V1_GameFrame) {
        self.init(
            state: GameState(p.state),
            menuOpen: p.menuOpen,
            mode: nonEmpty(p.gameMode),
            debug: p.hasDebug ? DebugInfo(p.debug) : nil
        )
    }
}

extension GameSnapshot.DebugInfo {
    init(_ p: Sc_Game_Telemetry_V1_GameDebugInfo) {
        self.init(
            fps: p.fps,
            frameTimeMs: p.frameTimeMs,
            mainThreadMs: p.mainThreadMs,
            renderThreadMs: p.renderThreadMs,
            gpuMs: p.hasGpuMs ? p.gpuMs : nil,
            videoMemory: p.hasVram ? .init(usedMB: p.vram.usedMb, budgetMB: p.vram.budgetMb) : nil,
            network: p.hasNetwork
                ? .init(
                    pingMs: p.network.pingMs,
                    packetLossPercent: p.network.packetLossPercent,
                    bitsPerSecondIn: p.network.bitsPerSecondIn,
                    bitsPerSecondOut: p.network.bitsPerSecondOut
                )
                : nil,
            server: p.hasServer
                ? .init(
                    fps: p.server.fps,
                    minFrameTimeMs: p.server.minFrameTimeMs,
                    maxFrameTimeMs: p.server.maxFrameTimeMs,
                    hitchCount: p.server.hitchCount
                )
                : nil,
            universeTime: date(unixMilliseconds: p.universeTimeUnixMs),
            shardID: p.hasShardID ? nonEmpty(p.shardID) : nil,
            shardName: p.hasShardName ? nonEmpty(p.shardName) : nil
        )
    }
}

// MARK: - Vehicle

extension VehicleSnapshot {
    init(_ p: Sc_Game_Telemetry_V1_VehicleState) {
        self.init(
            name: nonEmpty(p.name),
            className: nonEmpty(p.className),
            manufacturer: nonEmpty(p.manufacturer),
            type: VehicleType(p.type),
            lightsEnabled: p.lightsEnabled,
            doors: p.hasDoors
                ? Doors(open: DoorOpenState(p.doors.openState), lock: DoorLockState(p.doors.lockState))
                : nil,
            annunciators: p.hasAnnunciators ? Annunciators(p.annunciators) : nil,
            flight: p.hasFlight ? Flight(p.flight) : nil,
            power: p.hasPower ? Power(p.power) : nil,
            shields: p.hasShields ? Shields(level: p.shields.level, faces: p.shields.faces) : nil,
            health: p.hasHealth ? p.health : nil,
            masterMode: p.hasMasterMode
                ? MasterMode(mode: VehicleMasterMode(p.masterMode.mode), spooled: p.masterMode.spooled)
                : nil,
            quantumTravel: p.hasQuantumTravel ? QuantumTravel(p.quantumTravel) : nil
        )
    }
}

extension VehicleSnapshot.Annunciators {
    init(_ p: Sc_Game_Telemetry_V1_VehicleAnnunciator) {
        self.init(
            power: AnnunciatorState(p.pwr),
            weapons: AnnunciatorState(p.wpn),
            thrusters: AnnunciatorState(p.thr),
            shields: AnnunciatorState(p.shld),
            cooling: AnnunciatorState(p.cool),
            quantumDrive: AnnunciatorState(p.qdrv),
            radar: AnnunciatorState(p.radr),
            proximity: AnnunciatorState(p.prox),
            hit: AnnunciatorState(p.hit),
            missile: AnnunciatorState(p.misl)
        )
    }
}

extension VehicleSnapshot.Flight {
    init(_ p: Sc_Game_Telemetry_V1_VehicleFlight) {
        self.init(
            state: p.hasState
                ? VehicleSnapshot.FlightState(
                    isLanded: p.state.isLanded,
                    gear: p.state.hasGear ? DeploymentState(p.state.gear) : nil,
                    vtol: p.state.hasVtol ? DeploymentState(p.state.vtol) : nil,
                    transformation: p.state.hasTransformation ? DeploymentState(p.state.transformation) : nil
                )
                : nil,
            settings: p.hasSettings ? VehicleSnapshot.FlightSettings(p.settings) : nil,
            instruments: p.hasInstruments ? VehicleSnapshot.Instruments(p.instruments) : nil
        )
    }
}

extension VehicleSnapshot.FlightSettings {
    init(_ p: Sc_Game_Telemetry_V1_VehicleFlightSettings) {
        func a(_ has: Bool, _ value: Sc_Game_Telemetry_V1_Availability) -> Availability? {
            has ? Availability(value) : nil
        }
        self.init(
            coupled: a(p.hasIfcsCoupled, p.ifcsCoupled),
            enhancedStickPrecision: a(p.hasIfcsEsp, p.ifcsEsp),
            gravityCompensation: a(p.hasIfcsGravityCompensation, p.ifcsGravityCompensation),
            gSafe: a(p.hasIfcsGSafe, p.ifcsGSafe),
            cruiseMode: a(p.hasIfcsCruiseMode, p.ifcsCruiseMode),
            spacebrakeEnablesBoost: p.ifcsSpacebreakEnablesBoost,
            speedLimiter: a(p.hasIfcsSpeedLimiter, p.ifcsSpeedLimiter),
            proximityAssist: a(p.hasIfcsProximityAssist, p.ifcsProximityAssist),
            proximityAssistLanding: a(p.hasIfcsProximityAssistLanding, p.ifcsProximityAssistLanding),
            stability: a(p.hasIfcsStability, p.ifcsStability),
            ifcsCore: a(p.hasIfcsCore, p.ifcsCore),
            advancedHUDInSCM: p.advancedHudEnabledScm,
            advancedHUDInNav: p.advancedHudEnabledNav,
            advancedHUDLabels: p.advancedHudLabels,
            coursePrediction: p.coursePrediction,
            windCompensation: a(p.hasIfcsWindCompensation, p.ifcsWindCompensation),
            gSafeDisabledByBoost: p.ifcsGSafeDisabledByBoost,
            commandBehaviour: a(p.hasIfcsCommandBehaviour, p.ifcsCommandBehaviour),
            lightAmplification: p.flightLightAmplification
        )
    }
}

extension VehicleSnapshot.Instruments {
    init(_ p: Sc_Game_Telemetry_V1_VehicleFlightInstruments) {
        self.init(
            speed: p.speed,
            hydrogenFuel: p.hydrogenFuel,
            quantumFuel: p.hasQuantumFuel ? p.quantumFuel : nil,
            gMeter: p.hasGMeter ? Gauge(p.gMeter) : nil,
            boost: p.hasBoost
                ? VehicleSnapshot.Boost(
                    engaged: p.boost.engaged,
                    output: p.boost.output,
                    reserves: p.boost.reserves,
                    critical: p.boost.critical
                )
                : nil,
            altitude: p.hasAltitude ? p.altitude : nil,
            radarAltitude: p.radarAltitude,
            verticalSpeed: p.verticalSpeedIndicator,
            atmosphericDensity: p.atmosphericDensity,
            heading: p.heading
        )
    }
}

extension VehicleSnapshot.Power {
    init(_ p: Sc_Game_Telemetry_V1_VehiclePowerState) {
        self.init(
            powerplants: p.powerplants,
            engines: p.engines,
            weapons: p.weapons,
            coolers: p.coolers,
            lifeSupport: p.lifeSupport,
            gravityGenerators: p.gravityGenerators,
            sensors: p.sensors,
            shieldGenerators: p.shieldGenerators,
            shieldEmitters: p.shieldEmitters
        )
    }
}

extension VehicleSnapshot.QuantumTravel {
    init(_ p: Sc_Game_Telemetry_V1_VehicleQuantumTravel) {
        self.init(
            state: QuantumTravelState(p.state),
            spoolRatio: p.spoolRatio,
            calibrationRatio: p.calibrationRatio,
            destination: p.hasDestination && !p.destination.displayName.isEmpty ? LocationName(p.destination) : nil,
            etaSeconds: p.hasEtaSeconds ? p.etaSeconds : nil,
            remainingDistance: p.hasRemainingDistanceM ? p.remainingDistanceM : nil
        )
    }
}

// MARK: - Weapons

extension WeaponsSnapshot {
    init(_ p: Sc_Game_Telemetry_V1_WeaponsFrame) {
        self.init(
            settings: p.hasSettings
                ? Settings(
                    fallbackConvergenceDistance: p.settings.fallbackConvergenceDistance,
                    magnifiedUI: p.settings.magnifiedUi,
                    precisionLines: p.settings.precisionLines,
                    staggeredFire: p.settings.staggeredFire,
                    lagPips: p.settings.useLagPips,
                    singlePip: p.settings.useSinglePips,
                    fadingPips: p.settings.useFadingPips,
                    gimbalsLocked: p.settings.gimbalsLocked
                )
                : nil,
            presetIndex: p.presetIndex,
            presetName: nonEmpty(p.presetName),
            weapons: p.weapons.map {
                Weapon(name: $0.name, isPowered: $0.isPowered, readyToFire: $0.readyToFire, inActivePreset: $0.containedInPreset)
            },
            countermeasures: p.countermeasures.map {
                Countermeasure(type: CountermeasureType($0.type), amount: $0.amount)
            }
        )
    }
}

// MARK: - Actor

extension ActorSnapshot {
    init(_ p: Sc_Game_Telemetry_V1_ActorFrame) {
        self.init(
            vitals: p.hasVitals ? Vitals(p.vitals) : nil,
            state: p.hasState ? State(p.state) : nil,
            environment: p.hasEnvironment
                ? Environment(
                    externalTemperature: p.environment.externalTemperature,
                    ambientRadiationRate: p.environment.ambientRadiationRate,
                    breathableAtmosphere: p.environment.breathableAtmosphere
                )
                : nil
        )
    }
}

extension ActorSnapshot.Vitals {
    init(_ p: Sc_Game_Telemetry_V1_ActorVitals) {
        self.init(
            health: p.hasHealth ? Gauge(p.health) : nil,
            oxygen: p.hasOxygen ? Gauge(p.oxygen) : nil,
            hunger: p.hasHunger ? Gauge(p.hunger) : nil,
            thirst: p.hasThirst ? Gauge(p.thirst) : nil,
            bodyTemperature: p.hasBodyTemperature ? Gauge(p.bodyTemperature) : nil,
            heartRate: p.heartRate,
            gravity: p.gravity,
            pressure: p.pressure,
            intoxicationLevel: Int(p.intoxicationLevel)
        )
    }
}

extension ActorSnapshot.State {
    init(_ p: Sc_Game_Telemetry_V1_ActorState) {
        self.init(
            locomotion: LocomotionState(p.locomotion),
            crewRole: CrewRole(p.crewRole),
            seatName: nonEmpty(p.seatName),
            uecBalance: p.uecBalance == 0 ? nil : p.uecBalance,
            operatorMode: p.hasOperatorMode ? OperatorMode(p.operatorMode) : nil,
            location: p.hasLocation ? ActorSnapshot.Location(p.location) : nil,
            trackedContract: p.hasTrackedContract
                ? TrackedContractFrame(
                    revision: p.trackedContract.revision,
                    details: p.trackedContract.hasDetails ? ContractDetails(p.trackedContract.details) : nil
                )
                : nil,
            crimeStat: p.crimeStat,
            playerName: nonEmpty(p.playerName)
        )
    }
}

extension ActorSnapshot.Location {
    init(_ p: Sc_Game_Telemetry_V1_ActorLocation) {
        self.init(
            hierarchy: p.hierarchy.compactMap(LocationName.init),
            jurisdiction: p.hasJurisdiction ? LocationName(p.jurisdiction) : nil,
            armisticeZone: p.armisticeZone
        )
    }
}

extension ContractDetails {
    init(_ p: Sc_Game_Telemetry_V1_ContractDetails) {
        self.init(
            contractID: nonEmpty(p.contractID),
            title: p.title,
            giverName: nonEmpty(p.giverName),
            currentObjective: p.hasCurrentObjective ? nonEmpty(p.currentObjective.text) : nil,
            objectivesCompleted: p.objectivesCompleted,
            objectivesTotal: p.objectivesTotal,
            endsAt: p.hasEndsAtUnixMs ? date(unixMilliseconds: p.endsAtUnixMs) : nil
        )
    }
}

// MARK: - Force feedback

extension ForceFeedbackSnapshot {
    init(_ p: Sc_Game_Telemetry_V1_ForceFeedbackFrame) {
        func axis(_ has: Bool, _ v: Sc_Game_Telemetry_V1_AxisFeedback) -> Axis? {
            has ? Axis(resistance: v.resistance, damping: v.damping) : nil
        }
        func axes(_ has: Bool, _ v: Sc_Game_Telemetry_V1_FeedbackAxes) -> Axes? {
            has ? Axes(x: axis(v.hasX, v.x), y: axis(v.hasY, v.y), z: axis(v.hasZ, v.z)) : nil
        }
        self.init(
            angular: axes(p.hasAngular, p.angular),
            linear: axes(p.hasLinear, p.linear),
            gunfire: p.gunfire,
            stickShaker: p.stickShaker
        )
    }
}
