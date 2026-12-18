import Foundation
import Observation
import StarTelemetryProto

/// App-facing state for SwiftUI.
///
/// Every frame is processed (events and contract details are never missed), but `frame` is
/// published at most `displayRate` times a second so views don't redraw at the full stream rate.
@MainActor
@Observable
public final class TelemetryStore {
    /// An event with the frame time it arrived in.
    public struct EventRecord: Sendable, Equatable, Identifiable {
        public let id: UInt64
        public let kind: GameEventKind
        public let gameTime: Date
        public let sequence: UInt64
    }

    // MARK: Published state

    public private(set) var status: ConnectionStatus = .idle
    /// The newest frame, published at up to `displayRate`.
    public private(set) var frame: TelemetryFrame?
    /// The tracked contract with its kept details.
    public private(set) var contract: ContractTracker.Tracked?
    /// Recent events, newest last, at most `eventHistoryLimit`.
    public private(set) var events: [EventRecord] = []
    /// Actions the game allows this session. Empty when actions are off or not connected.
    public private(set) var actions: [TriggerableAction] = []
    /// Frames received per second, measured over the last second.
    public private(set) var framesPerSecond: Double = 0
    /// Frames skipped by the game (gaps in `sequence`) since the store started.
    public private(set) var droppedFrames: UInt64 = 0
    /// True while frames are being written to a capture file.
    public private(set) var isRecording = false

    // MARK: Configuration

    public let source: any TelemetrySource
    public let displayRate: Double
    public let eventHistoryLimit: Int

    // MARK: Internals

    @ObservationIgnored private var pending: TelemetryFrame?
    @ObservationIgnored private var lastPublish: ContinuousClock.Instant?
    @ObservationIgnored private var flushTask: Task<Void, Never>?
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var tracker = ContractTracker()
    @ObservationIgnored private var lastSequence: UInt64?
    @ObservationIgnored private var eventCounter: UInt64 = 0
    @ObservationIgnored private var arrivals: [ContinuousClock.Instant] = []
    @ObservationIgnored private var lastTrigger: [String: ContinuousClock.Instant] = [:]
    @ObservationIgnored private var recorder: Recorder?

    public init(source: any TelemetrySource, displayRate: Double = 15, eventHistoryLimit: Int = 100) {
        self.source = source
        self.displayRate = max(1, displayRate)
        self.eventHistoryLimit = max(1, eventHistoryLimit)
    }

    /// Starts consuming the source. Calling it again restarts.
    public func start() {
        stop()
        let updates = source.updates()
        runTask = Task { [weak self] in
            for await update in updates {
                guard let self else { return }
                self.handle(update)
            }
        }
    }

    /// Stops consuming. Call when the app goes to the background.
    public func stop() {
        runTask?.cancel()
        runTask = nil
        flushTask?.cancel()
        flushTask = nil
        status = .idle
        actions = []
    }

    // MARK: Actions

    /// Sends a game action. Call only from deliberate player input (a tap, a button press);
    /// never from telemetry changes. Repeats within 200 ms are refused locally with
    /// `.rateLimited`, matching the game's own limit.
    public func trigger(_ action: TriggerableAction, holdFor: Duration? = nil) async throws(TelemetryError) -> TriggerResult {
        let now = ContinuousClock.now
        if let last = lastTrigger[action.name], now - last < ActionHold.repeatWindow {
            return TriggerResult(status: .rateLimited, message: "Pressed again within 200 ms")
        }
        lastTrigger[action.name] = now
        return try await source.trigger(action.name, holdFor: action.holdable ? holdFor : nil)
    }

    // MARK: Recording

    /// Starts writing every raw frame to `url`, in arrival order. Overwrites an existing file.
    public func startRecording(to url: URL) throws {
        guard recorder == nil else { return }
        let writer = try CaptureWriter(url: url)
        let (stream, input) = AsyncStream<Sc_Game_Telemetry_V1_TelemetryStreamResponse>.makeStream()
        let drain = Task {
            for await raw in stream { try? await writer.append(raw) }
        }
        recorder = Recorder(writer: writer, input: input, drain: drain)
        isRecording = true
    }

    /// Stops recording and closes the file. Returns the number of frames written.
    @discardableResult
    public func stopRecording() async throws -> Int {
        guard let recorder else { return 0 }
        self.recorder = nil
        isRecording = false
        recorder.input.finish()
        await recorder.drain.value
        let count = await recorder.writer.frameCount
        try await recorder.writer.close()
        return count
    }

    private struct Recorder {
        let writer: CaptureWriter
        let input: AsyncStream<Sc_Game_Telemetry_V1_TelemetryStreamResponse>.Continuation
        let drain: Task<Void, Never>
    }

    // MARK: Update handling

    private func handle(_ update: TelemetryUpdate) {
        switch update {
        case .status(let newStatus):
            status = newStatus
            if !newStatus.isConnected {
                lastSequence = nil
                arrivals.removeAll()
                framesPerSecond = 0
                if tracker.clear() { contract = nil }
            }
        case .actions(let list):
            actions = list
        case .frame(let mapped, let raw):
            recorder?.input.yield(raw)
            absorb(mapped)
        }
    }

    private func absorb(_ mapped: TelemetryFrame) {
        let now = ContinuousClock.now

        // Sequence gaps. A repeated sequence is the same frame sent again.
        if let last = lastSequence {
            if mapped.header.sequence == last { return }
            if mapped.header.sequence > last + 1 { droppedFrames += mapped.header.sequence - last - 1 }
        }
        lastSequence = mapped.header.sequence

        // Rate.
        arrivals.append(now)
        arrivals.removeAll { now - $0 > .seconds(1) }
        framesPerSecond = Double(arrivals.count)

        // Events: never throttled.
        for kind in mapped.events {
            eventCounter += 1
            events.append(EventRecord(id: eventCounter, kind: kind, gameTime: mapped.header.gameTime, sequence: mapped.header.sequence))
        }
        if events.count > eventHistoryLimit { events.removeFirst(events.count - eventHistoryLimit) }

        // Contract: never throttled.
        if tracker.absorb(mapped) { contract = tracker.current }

        // Frame: throttled to displayRate, with a trailing publish so the last frame always shows.
        let minimumGap = Duration.seconds(1 / displayRate)
        if let lastPublish, now - lastPublish < minimumGap {
            pending = mapped
            if flushTask == nil {
                let wait = minimumGap - (now - lastPublish)
                flushTask = Task { [weak self] in
                    try? await Task.sleep(for: wait)
                    guard let self, !Task.isCancelled else { return }
                    self.flushTask = nil
                    if let pending = self.pending {
                        self.pending = nil
                        self.publish(pending)
                    }
                }
            }
        } else {
            pending = nil
            publish(mapped)
        }
    }

    private func publish(_ mapped: TelemetryFrame) {
        frame = mapped
        lastPublish = .now
    }
}
