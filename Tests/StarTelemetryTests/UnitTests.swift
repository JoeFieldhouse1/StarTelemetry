import Foundation
import Testing
@testable import StarTelemetry
import StarTelemetryProto

@Suite struct PassphraseTests {
    @Test func trimsWhitespace() throws {
        #expect(try Passphrase("  abc123 \n").value == "abc123")
    }

    @Test func buildsBearerHeader() throws {
        #expect(try Passphrase("abc").authorizationValue == "Bearer abc")
    }

    @Test func rejectsEmpty() {
        #expect(throws: Passphrase.ValidationError.empty) { try Passphrase("   ") }
    }

    @Test func rejectsNonASCII() {
        #expect(throws: Passphrase.ValidationError.notPrintableASCII) { try Passphrase("pässword") }
    }

    @Test func enforcesMaxLength() throws {
        _ = try Passphrase(String(repeating: "a", count: 128))
        #expect(throws: Passphrase.ValidationError.tooLong) { try Passphrase(String(repeating: "a", count: 129)) }
    }

    @Test func descriptionHidesValue() throws {
        #expect(!String(describing: try Passphrase("secret")).contains("secret"))
    }
}

@Suite struct EndpointTests {
    @Test func parsesHostOnly() {
        #expect(TelemetryEndpoint("192.168.1.20") == TelemetryEndpoint(host: "192.168.1.20", port: 2942))
    }

    @Test func parsesHostAndPort() {
        #expect(TelemetryEndpoint("gaming-pc.local:3000") == TelemetryEndpoint(host: "gaming-pc.local", port: 3000))
    }

    @Test func rejectsBadPort() {
        #expect(TelemetryEndpoint("host:0") == nil)
        #expect(TelemetryEndpoint("host:99999") == nil)
        #expect(TelemetryEndpoint("") == nil)
    }
}

@Suite struct BackoffTests {
    @Test func doublesThenClamps() {
        #expect(Backoff.base(attempt: 0) == .seconds(1))
        #expect(Backoff.base(attempt: 1) == .seconds(2))
        #expect(Backoff.base(attempt: 4) == .seconds(16))
        #expect(Backoff.base(attempt: 5) == .seconds(30))
        #expect(Backoff.base(attempt: 500) == .seconds(30))
    }

    @Test func jitterBandsDoNotOverlap() {
        for attempt in 0..<5 {
            #expect(Backoff.delay(attempt: attempt, unit: 1) < Backoff.delay(attempt: attempt + 1, unit: 0))
        }
    }

    @Test func jitterStaysInBand() {
        for attempt in 0..<8 {
            let base = Backoff.base(attempt: attempt)
            for unit in [-1.0, 0, 0.5, 1, 2] {
                let delay = Backoff.delay(attempt: attempt, unit: unit)
                #expect(delay >= base * 0.8 - .milliseconds(1))
                #expect(delay <= base * 1.2 + .milliseconds(1))
            }
        }
    }
}

@Suite struct CaptureTests {
    @Test func varintRoundTrips() {
        for value: UInt64 in [0, 1, 127, 128, 300, 16_383, 16_384, 1 << 35, .max] {
            var data = Data()
            Capture.appendVarint(value, to: &data)
            var offset = 0
            #expect(Capture.readVarint([UInt8](data), &offset) == value)
            #expect(offset == data.count)
        }
    }

    @Test func encodeDecodeRoundTrips() throws {
        var frame = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        frame.header.sequence = 42
        frame.game.state = .inGame
        var data = try Capture.encode(frame)
        data.append(try Capture.encode(frame))
        let decoded = try Capture.decode(data)
        #expect(decoded.count == 2)
        #expect(decoded[1].header.sequence == 42)
    }

    @Test func reportsTruncation() throws {
        var frame = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        frame.header.sequence = 7
        let data = try Capture.encode(frame).dropLast()
        #expect(throws: Capture.Error.truncated(atOffset: 0)) { try Capture.decode(Data(data)) }
    }

    @Test func readsTheMockScenario() throws {
        let frames = try Fixtures.scenario()
        #expect(frames.count == 450)
        #expect(frames.first?.header.sequence == 10_000)
        #expect(frames.last?.header.sequence == 10_449)
    }
}

@Suite struct MappingTests {
    @Test func unspecifiedEnumsBecomeNil() {
        var proto = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        proto.game.state = .unspecified
        #expect(TelemetryFrame(proto).game.state == nil)
    }

    @Test func unknownEnumsKeepTheirRawValue() {
        var proto = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        proto.game.state = .UNRECOGNIZED(99)
        #expect(TelemetryFrame(proto).game.state == .unrecognized(99))
    }

    @Test func zeroSentinelsBecomeNil() {
        var proto = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        proto.actor.state.uecBalance = 0
        proto.actor.state.playerName = ""
        proto.actor.state.seatName = ""
        let state = TelemetryFrame(proto).actor?.state
        #expect(state != nil)
        #expect(state?.uecBalance == nil)
        #expect(state?.playerName == nil)
        #expect(state?.seatName == nil)
        #expect(state?.locomotion == nil)
    }

    @Test func absentSubFramesAreNil() {
        let frame = TelemetryFrame(Sc_Game_Telemetry_V1_TelemetryStreamResponse())
        #expect(frame.vehicle == nil)
        #expect(frame.actor == nil)
        #expect(frame.weapons == nil)
        #expect(frame.turret == nil)
        #expect(frame.events.isEmpty)
    }

    @Test func mapsTheScenario() throws {
        let frames = try Fixtures.scenario().map(TelemetryFrame.init)
        // 200 ms per frame in the fixture: index = seconds × 5.
        #expect(frames[0].game.state == .frontEnd)
        #expect(frames[0].actor == nil)
        #expect(frames[30].events == [.actorSpawn])
        #expect(frames[30].actor?.state?.locomotion == .onFoot)
        #expect(frames[30].actor?.state?.crewRole == nil)
        #expect(frames[30].actor?.state?.location?.local?.displayName == "Area18")

        let seated = frames[110] // 22 s
        #expect(seated.vehicle?.name == "RSI Aurora Mk I MR")
        #expect(seated.vehicle?.type == .spaceship)
        #expect(seated.vehicle?.flight?.state?.gear == .deployed)
        #expect(seated.actor?.state?.crewRole == .pilot)
        #expect(seated.weapons?.countermeasures.first?.type == .decoy)

        let travelling = frames[250] // 50 s
        #expect(travelling.vehicle?.quantumTravel?.state == .traveling)
        #expect(travelling.vehicle?.quantumTravel?.destination?.displayName == "Lyria")
        #expect(travelling.vehicle?.quantumTravel?.etaSeconds == 20)
        #expect(travelling.vehicle?.flight?.instruments?.altitude == nil)
        #expect(travelling.game.debug?.shardName == "EU-West 110")
    }
}

@Suite struct ContractTrackerTests {
    @Test func keepsDetailsBetweenRevisions() throws {
        let frames = try Fixtures.scenario().map(TelemetryFrame.init)
        var tracker = ContractTracker()
        for frame in frames[0...150] { tracker.absorb(frame) } // to 30 s (frame 150 is the first with a contract)
        let first = try #require(tracker.current)
        #expect(first.revision == 1)
        #expect(first.details?.currentObjective == "Collect 3 boxes at Area18")

        // Frames after the first of a revision carry no details; the tracker keeps them.
        #expect(frames[160].actor?.state?.trackedContract?.details == nil)
        for frame in frames[150..<175] { tracker.absorb(frame) } // to 35 s
        #expect(tracker.current?.details?.title == "Covalex: Local Delivery")
        #expect(tracker.current?.isPending == false)

        tracker.absorb(frames[175])
        #expect(tracker.current?.revision == 2)
        #expect(tracker.current?.details?.objectivesCompleted == 1)
    }

    @Test func revisionWithoutDetailsIsPending() {
        var proto = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        proto.actor.state.trackedContract.revision = 3
        var tracker = ContractTracker()
        let changed = tracker.absorb(TelemetryFrame(proto))
        #expect(changed)
        #expect(tracker.current?.isPending == true)
    }

    @Test func clearsWhenNoContract() {
        var proto = Sc_Game_Telemetry_V1_TelemetryStreamResponse()
        proto.actor.state.trackedContract.revision = 1
        proto.actor.state.trackedContract.details.title = "X"
        var tracker = ContractTracker()
        tracker.absorb(TelemetryFrame(proto))
        let changed = tracker.absorb(TelemetryFrame(Sc_Game_Telemetry_V1_TelemetryStreamResponse()))
        #expect(changed)
        #expect(tracker.current == nil)
    }
}

@Suite struct ReplayerTests {
    @Test func replaysFramesInOrder() async throws {
        let frames = Array(try Fixtures.scenario().prefix(20))
        let replayer = CaptureReplayer(frames: frames, interval: .milliseconds(1), loops: false)
        var sequences: [UInt64] = []
        var sawConnected = false
        for await update in replayer.updates() {
            switch update {
            case .status(let status): if status == .connected { sawConnected = true }
            case .frame(let frame, _): sequences.append(frame.header.sequence)
            case .actions: break
            }
        }
        #expect(sawConnected)
        #expect(sequences == Array(10_000..<10_020))
    }
}

enum Fixtures {
    static func scenario() throws -> [Sc_Game_Telemetry_V1_TelemetryStreamResponse] {
        let url = try #require(Bundle.module.url(forResource: "scenario", withExtension: "pb", subdirectory: "Fixtures"))
        return try Capture.read(contentsOf: url)
    }
}
