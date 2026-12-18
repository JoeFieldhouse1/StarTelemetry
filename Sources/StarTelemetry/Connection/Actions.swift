/// A game action a client may trigger, from `ListTriggerableActions`.
public struct TriggerableAction: Sendable, Hashable, Identifiable {
    /// Stable engine action id, e.g. "v_ifcs_reset_gmeter_max".
    public var name: String
    public var category: String
    /// Whether the action can be held with `holdFor`.
    public var holdable: Bool

    public var id: String { name }

    public init(name: String, category: String, holdable: Bool) {
        self.name = name
        self.category = category
        self.holdable = holdable
    }
}

/// The game's answer to `TriggerGameAction`.
public enum TriggerStatus: Sendable, Equatable {
    case ok
    /// Not in the list from `ListTriggerableActions`.
    case unknownAction
    /// The action map it belongs to isn't active (e.g. a flight action while on foot).
    case mapInactive
    /// The same action was triggered within 200 ms, or a hold of it is still active.
    case rateLimited
    case failed
    /// `holdFor` was used with an action that isn't holdable.
    case holdNotAllowed
    /// The game is blocking the action right now (cutscene, menu, pilot incapacitated).
    case filtered
    case unrecognized(Int)
}

public struct TriggerResult: Sendable, Equatable {
    public var status: TriggerStatus
    public var message: String

    public init(status: TriggerStatus, message: String) {
        self.status = status
        self.message = message
    }
}

/// Licence note (Star Citizen Developer Terms, section 4): an action must only ever be sent
/// because the player deliberately asked for it, e.g. by tapping a button. Telemetry may
/// update the display, but must never trigger an action by itself.
public enum ActionHold {
    /// The game clamps holds to 10 seconds.
    public static let maximum: Duration = .seconds(10)
    /// The game rate-limits repeats of the same action within this window.
    public static let repeatWindow: Duration = .milliseconds(200)
}
