import Foundation
import Testing
@testable import StarTelemetry

/// Runs against Tools/mock-server. Start it first, then:
///
///     STAR_TELEMETRY_MOCK_PORT=2942 swift test
///
/// Skipped when STAR_TELEMETRY_MOCK_PORT isn't set.
@Suite(.enabled(if: MockServer.port != nil, "Set STAR_TELEMETRY_MOCK_PORT and start Tools/mock-server"))
struct MockServerTests {
    @Test func connectsAndStreams() async throws {
        let client = TelemetryClient(endpoint: MockServer.endpoint, passphrase: try Passphrase("test-passphrase"))
        var statuses: [ConnectionStatus] = []
        var actions: [TriggerableAction] = []
        var frames = 0
        for await update in client.updates() {
            switch update {
            case .status(let status): statuses.append(status)
            case .actions(let list): if !list.isEmpty { actions = list }
            case .frame: frames += 1
            }
            if frames >= 5 { break }
        }
        #expect(statuses.prefix(2) == [.connecting, .connected])
        #expect(actions.contains { $0.name == "v_invoke_ping" && $0.holdable })
        #expect(frames == 5)
    }

    @Test func stopsOnWrongPassphrase() async throws {
        let client = TelemetryClient(endpoint: MockServer.endpoint, passphrase: try Passphrase("wrong-passphrase"))
        var last: ConnectionStatus?
        for await update in client.updates() {
            if case .status(let status) = update { last = status }
        }
        #expect(last == .unauthenticated)
    }

    @Test func triggersAnAction() async throws {
        let client = TelemetryClient(endpoint: MockServer.endpoint, passphrase: try Passphrase("test-passphrase"))
        var result: TriggerResult?
        for await update in client.updates() {
            if case .status(.connected) = update {
                result = try await client.trigger("v_ifcs_reset_gmeter_max", holdFor: nil)
                break
            }
        }
        #expect(result?.status == .ok)
    }

    @Test func triggerWithoutSessionFails() async throws {
        let client = TelemetryClient(endpoint: MockServer.endpoint, passphrase: try Passphrase("test-passphrase"))
        await #expect(throws: TelemetryError.notConnected) {
            _ = try await client.trigger("v_lights", holdFor: nil)
        }
    }

    @Test func retriesWhenNothingListens() async throws {
        let client = TelemetryClient(endpoint: TelemetryEndpoint(host: "127.0.0.1", port: 1), passphrase: try Passphrase("x"))
        var sawRetry = false
        for await update in client.updates() {
            if case .status(.waitingToRetry) = update {
                sawRetry = true
                break
            }
        }
        #expect(sawRetry)
    }
}

enum MockServer {
    static let port = ProcessInfo.processInfo.environment["STAR_TELEMETRY_MOCK_PORT"].flatMap(Int.init)
    static var endpoint: TelemetryEndpoint { TelemetryEndpoint(host: "127.0.0.1", port: port ?? 2942) }
}
