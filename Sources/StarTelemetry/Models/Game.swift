import Foundation

/// Game session state. Always present in a frame.
public struct GameSnapshot: Sendable, Equatable {
    public var state: GameState?
    /// True while the pause menu is open.
    public var menuOpen: Bool
    /// Game mode id, e.g. "SC_Default". `nil` when unknown.
    public var mode: String?
    /// Present in every frame while Game Telemetry Debug Info is on. Refreshed about once a second.
    public var debug: DebugInfo?

    public init(state: GameState? = nil, menuOpen: Bool = false, mode: String? = nil, debug: DebugInfo? = nil) {
        self.state = state
        self.menuOpen = menuOpen
        self.mode = mode
        self.debug = debug
    }

    public struct DebugInfo: Sendable, Equatable {
        public var fps: Float
        public var frameTimeMs: Float
        public var mainThreadMs: Float
        public var renderThreadMs: Float
        public var gpuMs: Float?
        public var videoMemory: VideoMemory?
        public var network: Network?
        public var server: Server?
        /// The in-game universe clock.
        public var universeTime: Date
        public var shardID: String?
        public var shardName: String?

        public init(
            fps: Float = 0, frameTimeMs: Float = 0, mainThreadMs: Float = 0, renderThreadMs: Float = 0,
            gpuMs: Float? = nil, videoMemory: VideoMemory? = nil, network: Network? = nil,
            server: Server? = nil, universeTime: Date = Date(timeIntervalSince1970: 0),
            shardID: String? = nil, shardName: String? = nil
        ) {
            self.fps = fps
            self.frameTimeMs = frameTimeMs
            self.mainThreadMs = mainThreadMs
            self.renderThreadMs = renderThreadMs
            self.gpuMs = gpuMs
            self.videoMemory = videoMemory
            self.network = network
            self.server = server
            self.universeTime = universeTime
            self.shardID = shardID
            self.shardName = shardName
        }
    }

    public struct VideoMemory: Sendable, Equatable {
        public var usedMB: UInt32
        public var budgetMB: UInt32
        public init(usedMB: UInt32 = 0, budgetMB: UInt32 = 0) {
            self.usedMB = usedMB
            self.budgetMB = budgetMB
        }
    }

    public struct Network: Sendable, Equatable {
        public var pingMs: Float
        public var packetLossPercent: Float
        public var bitsPerSecondIn: UInt32
        public var bitsPerSecondOut: UInt32
        public init(pingMs: Float = 0, packetLossPercent: Float = 0, bitsPerSecondIn: UInt32 = 0, bitsPerSecondOut: UInt32 = 0) {
            self.pingMs = pingMs
            self.packetLossPercent = packetLossPercent
            self.bitsPerSecondIn = bitsPerSecondIn
            self.bitsPerSecondOut = bitsPerSecondOut
        }
    }

    public struct Server: Sendable, Equatable {
        public var fps: Float
        public var minFrameTimeMs: Float
        public var maxFrameTimeMs: Float
        public var hitchCount: UInt32
        public init(fps: Float = 0, minFrameTimeMs: Float = 0, maxFrameTimeMs: Float = 0, hitchCount: UInt32 = 0) {
            self.fps = fps
            self.minFrameTimeMs = minFrameTimeMs
            self.maxFrameTimeMs = maxFrameTimeMs
            self.hitchCount = hitchCount
        }
    }
}

/// Weapon controls. Present while they're available.
public struct WeaponsSnapshot: Sendable, Equatable {
    public var settings: Settings?
    /// 0-based index of the active preset group.
    public var presetIndex: UInt32
    /// Name of the active preset group. `nil` when empty.
    public var presetName: String?
    public var weapons: [Weapon]
    public var countermeasures: [Countermeasure]

    public init(settings: Settings? = nil, presetIndex: UInt32 = 0, presetName: String? = nil, weapons: [Weapon] = [], countermeasures: [Countermeasure] = []) {
        self.settings = settings
        self.presetIndex = presetIndex
        self.presetName = presetName
        self.weapons = weapons
        self.countermeasures = countermeasures
    }

    public struct Settings: Sendable, Equatable {
        public var fallbackConvergenceDistance: Bool
        public var magnifiedUI: Bool
        public var precisionLines: Bool
        public var staggeredFire: Bool
        public var lagPips: Bool
        public var singlePip: Bool
        public var fadingPips: Bool
        public var gimbalsLocked: Bool
        public init(
            fallbackConvergenceDistance: Bool = false, magnifiedUI: Bool = false, precisionLines: Bool = false,
            staggeredFire: Bool = false, lagPips: Bool = false, singlePip: Bool = false,
            fadingPips: Bool = false, gimbalsLocked: Bool = false
        ) {
            self.fallbackConvergenceDistance = fallbackConvergenceDistance
            self.magnifiedUI = magnifiedUI
            self.precisionLines = precisionLines
            self.staggeredFire = staggeredFire
            self.lagPips = lagPips
            self.singlePip = singlePip
            self.fadingPips = fadingPips
            self.gimbalsLocked = gimbalsLocked
        }
    }

    public struct Weapon: Sendable, Equatable {
        public var name: String
        public var isPowered: Bool
        public var readyToFire: Bool
        /// In the active preset group.
        public var inActivePreset: Bool
        public init(name: String = "", isPowered: Bool = false, readyToFire: Bool = false, inActivePreset: Bool = false) {
            self.name = name
            self.isPowered = isPowered
            self.readyToFire = readyToFire
            self.inActivePreset = inActivePreset
        }
    }

    public struct Countermeasure: Sendable, Equatable {
        public var type: CountermeasureType?
        public var amount: UInt32
        public init(type: CountermeasureType? = nil, amount: UInt32 = 0) {
            self.type = type
            self.amount = amount
        }
    }
}

/// Force feedback and haptics for input devices. All values 0…1.
public struct ForceFeedbackSnapshot: Sendable, Equatable {
    /// x = pitch, y = roll, z = yaw.
    public var angular: Axes?
    /// x = lateral, y = longitudinal, z = vertical.
    public var linear: Axes?
    /// Weapon recoil intensity.
    public var gunfire: Float
    /// Stall or danger warning intensity.
    public var stickShaker: Float

    public init(angular: Axes? = nil, linear: Axes? = nil, gunfire: Float = 0, stickShaker: Float = 0) {
        self.angular = angular
        self.linear = linear
        self.gunfire = gunfire
        self.stickShaker = stickShaker
    }

    public struct Axis: Sendable, Equatable {
        public var resistance: Float
        public var damping: Float
        public init(resistance: Float = 0, damping: Float = 0) {
            self.resistance = resistance
            self.damping = damping
        }
    }

    public struct Axes: Sendable, Equatable {
        public var x: Axis?
        public var y: Axis?
        public var z: Axis?
        public init(x: Axis? = nil, y: Axis? = nil, z: Axis? = nil) {
            self.x = x
            self.y = y
            self.z = z
        }
    }
}

/// Present while operating a manned turret.
public struct TurretSnapshot: Sendable, Equatable {
    public var lightAmplification: Bool
    public init(lightAmplification: Bool = false) {
        self.lightAmplification = lightAmplification
    }
}
