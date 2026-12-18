import Foundation
import StarTelemetryProto
import SwiftProtobuf

/// Capture files: a sequence of length-delimited `TelemetryStreamResponse` messages
/// (a varint byte length, then the message bytes).
///
/// This is the same format the SDK's mock server replays, so recordings made by the app can
/// be served by `Tools/mock-server`, and the reverse.
///
/// Licence note (Star Citizen Developer Terms, section 5): captures are the player's telemetry.
/// Keep them on the device, exclude them from iCloud backup/sync, and let the player delete them.
public enum Capture {
    public enum Error: Swift.Error, Sendable, Equatable {
        case truncated(atOffset: Int)
        case lengthTooLarge(atOffset: Int)
        case invalidMessage(atOffset: Int)
    }

    /// Frames larger than this are treated as corrupt.
    static let maxMessageLength = 16 * 1024 * 1024

    /// Encodes one frame with its length prefix.
    public static func encode(_ frame: Sc_Game_Telemetry_V1_TelemetryStreamResponse) throws -> Data {
        let body: Data = try frame.serializedBytes()
        var out = Data()
        out.reserveCapacity(body.count + 5)
        appendVarint(UInt64(body.count), to: &out)
        out.append(body)
        return out
    }

    /// Decodes every frame in `data`.
    public static func decode(_ data: Data) throws(Error) -> [Sc_Game_Telemetry_V1_TelemetryStreamResponse] {
        var frames: [Sc_Game_Telemetry_V1_TelemetryStreamResponse] = []
        let bytes = [UInt8](data)
        var offset = 0
        while offset < bytes.count {
            let start = offset
            guard let length = readVarint(bytes, &offset) else { throw .truncated(atOffset: start) }
            guard length <= UInt64(maxMessageLength) else { throw .lengthTooLarge(atOffset: start) }
            let end = offset + Int(length)
            guard end <= bytes.count else { throw .truncated(atOffset: start) }
            do {
                frames.append(try Sc_Game_Telemetry_V1_TelemetryStreamResponse(serializedBytes: bytes[offset..<end]))
            } catch {
                throw .invalidMessage(atOffset: start)
            }
            offset = end
        }
        return frames
    }

    public static func read(contentsOf url: URL) throws -> [Sc_Game_Telemetry_V1_TelemetryStreamResponse] {
        try decode(try Data(contentsOf: url))
    }

    static func appendVarint(_ value: UInt64, to data: inout Data) {
        var v = value
        while v >= 0x80 {
            data.append(UInt8(truncatingIfNeeded: v) | 0x80)
            v >>= 7
        }
        data.append(UInt8(v))
    }

    static func readVarint(_ bytes: [UInt8], _ offset: inout Int) -> UInt64? {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while offset < bytes.count, shift < 64 {
            let byte = bytes[offset]
            offset += 1
            result |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return result }
            shift += 7
        }
        return nil
    }
}

/// Appends frames to a capture file as they arrive.
public actor CaptureWriter {
    private let handle: FileHandle
    public let url: URL
    public private(set) var frameCount = 0

    /// Creates (or truncates) the file at `url`.
    public init(url: URL) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        handle = try FileHandle(forWritingTo: url)
        self.url = url
    }

    public func append(_ frame: Sc_Game_Telemetry_V1_TelemetryStreamResponse) throws {
        try handle.write(contentsOf: try Capture.encode(frame))
        frameCount += 1
    }

    public func close() throws {
        try handle.close()
    }
}

/// Plays a capture back as a `TelemetrySource`: for SwiftUI previews, tests and
/// developing away from the game.
public struct CaptureReplayer: TelemetrySource {
    public let frames: [Sc_Game_Telemetry_V1_TelemetryStreamResponse]
    public let interval: Duration
    public let loops: Bool
    public let actions: [TriggerableAction]

    /// - Parameters:
    ///   - interval: time between frames. The game's default is 50 ms (20 Hz).
    ///   - loops: start again after the last frame.
    public init(
        frames: [Sc_Game_Telemetry_V1_TelemetryStreamResponse],
        interval: Duration = .milliseconds(50),
        loops: Bool = true,
        actions: [TriggerableAction] = []
    ) {
        self.frames = frames
        self.interval = interval
        self.loops = loops
        self.actions = actions
    }

    public init(contentsOf url: URL, interval: Duration = .milliseconds(50), loops: Bool = true) throws {
        self.init(frames: try Capture.read(contentsOf: url), interval: interval, loops: loops)
    }

    public func updates() -> AsyncStream<TelemetryUpdate> {
        let frames = frames, interval = interval, loops = loops, actions = actions
        return AsyncStream(bufferingPolicy: .bufferingNewest(256)) { continuation in
            let task = Task {
                continuation.yield(.status(.connected))
                continuation.yield(.actions(actions))
                repeat {
                    for raw in frames {
                        if Task.isCancelled { break }
                        continuation.yield(.frame(TelemetryFrame(raw), raw: raw))
                        try? await Task.sleep(for: interval)
                    }
                } while loops && !Task.isCancelled && !frames.isEmpty
                continuation.yield(.status(.idle))
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Replays have no game to act on; every action reports `.ok` without doing anything.
    public func trigger(_ actionName: String, holdFor: Duration?) async throws(TelemetryError) -> TriggerResult {
        TriggerResult(status: .ok, message: "Replay: \(actionName) not sent")
    }
}
