/// Keeps the tracked contract's details across frames.
///
/// The game sends `ContractDetails` once per revision, then only the revision number.
/// Port of `ContractLatch` from the SDK's Rust client.
public struct ContractTracker: Sendable, Equatable {
    public struct Tracked: Sendable, Equatable {
        /// The newest revision seen.
        public var revision: UInt32
        /// The newest details received, possibly for an older revision.
        public var details: ContractDetails?
        /// The revision `details` belongs to.
        public var detailsRevision: UInt32

        /// True while the details are older than the current revision.
        public var isPending: Bool { detailsRevision != revision }
    }

    public private(set) var current: Tracked?

    public init() {}

    /// Absorbs a frame. Returns whether `current` changed.
    @discardableResult
    public mutating func absorb(_ frame: TelemetryFrame) -> Bool {
        guard let contract = frame.actor?.state?.trackedContract, contract.revision != 0 else {
            return clear()
        }
        let revision = contract.revision
        switch (current, contract.details) {
        case (var kept?, let details?) where kept.detailsRevision == revision:
            if kept.details == details && kept.revision == revision { return false }
            kept.revision = revision
            kept.details = details
            current = kept
            return true
        case (_, let details?):
            current = Tracked(revision: revision, details: details, detailsRevision: revision)
            return true
        case (var kept?, nil):
            let changed = kept.revision != revision
            kept.revision = revision
            current = kept
            return changed
        case (nil, nil):
            current = Tracked(revision: revision, details: nil, detailsRevision: 0)
            return true
        }
    }

    /// Forgets the contract. Returns whether there was one.
    @discardableResult
    public mutating func clear() -> Bool {
        defer { current = nil }
        return current != nil
    }
}
