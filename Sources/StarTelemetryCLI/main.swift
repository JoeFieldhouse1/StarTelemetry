// star-telemetry-cli: a test harness for StarTelemetry.
//
//   swift run star-telemetry-cli --host 192.168.1.20
//   swift run star-telemetry-cli --host 127.0.0.1 --record session.pb --seconds 60
//   swift run star-telemetry-cli --replay session.pb
//   swift run star-telemetry-cli --host 192.168.1.20 --trigger v_ifcs_reset_gmeter_max
//
// The passphrase is read from the STAR_TELEMETRY_PASSPHRASE environment variable, so it
// doesn't end up in your shell history. --passphrase works too.

import Foundation
import StarTelemetry
import StarTelemetryProto

struct Options {
    var host = "127.0.0.1"
    var port = TelemetryEndpoint.defaultPort
    var passphrase = ProcessInfo.processInfo.environment["STAR_TELEMETRY_PASSPHRASE"]
    var record: String?
    var replay: String?
    var seconds: Double?
    var trigger: String?
    var holdMs: Int?
    var verbose = false
}

func usage() -> Never {
    print("""
    Usage: star-telemetry-cli [options]
      --host <ip>          Gaming PC address (default 127.0.0.1)
      --port <n>           Port (default 2942)
      --passphrase <p>     Or set STAR_TELEMETRY_PASSPHRASE
      --record <file>      Write raw frames to a capture file
      --replay <file>      Play a capture file instead of connecting
      --seconds <n>        Stop after n seconds
      --trigger <action>   Send one game action after connecting, then keep streaming
      --hold-ms <n>        Hold the triggered action (holdable actions only)
      --verbose            Print every frame's header
    """)
    exit(2)
}

func parse() -> Options {
    var options = Options()
    var args = CommandLine.arguments.dropFirst()
    func value() -> String {
        guard let next = args.popFirst() else { usage() }
        return next
    }
    func number<T: LosslessStringConvertible>(_ type: T.Type) -> T {
        guard let parsed = T(value()) else { usage() }
        return parsed
    }
    while let arg = args.popFirst() {
        switch arg {
        case "--host": options.host = value()
        case "--port": options.port = number(Int.self)
        case "--passphrase": options.passphrase = value()
        case "--record": options.record = value()
        case "--replay": options.replay = value()
        case "--seconds": options.seconds = number(Double.self)
        case "--trigger": options.trigger = value()
        case "--hold-ms": options.holdMs = number(Int.self)
        case "--verbose": options.verbose = true
        case "-h", "--help": usage()
        default:
            print("Unknown option \(arg)")
            usage()
        }
    }
    return options
}

func describe(_ frame: TelemetryFrame) -> String {
    var parts = ["#\(frame.header.sequence)"]
    if let state = frame.game.state { parts.append("game=\(state)") }
    if frame.game.menuOpen { parts.append("menu") }
    if let actor = frame.actor {
        if let state = actor.state {
            if let name = state.playerName { parts.append("player=\(name)") }
            if let locomotion = state.locomotion { parts.append("\(locomotion)") }
            if let local = state.location?.local { parts.append("at=\(local.displayName)") }
        }
        if let vitals = actor.vitals {
            if let health = vitals.health, let ratio = health.ratio { parts.append(String(format: "hp=%.0f%%", ratio * 100)) }
            parts.append(String(format: "hr=%.0f", vitals.heartRate))
        }
    }
    if let vehicle = frame.vehicle {
        parts.append("vehicle=\(vehicle.name ?? vehicle.className ?? "?")")
        if let instruments = vehicle.flight?.instruments {
            parts.append(String(format: "spd=%.0fm/s hdg=%.0f°", instruments.speed, instruments.heading))
        }
        if let qt = vehicle.quantumTravel, let state = qt.state {
            var text = "qt=\(state)"
            if let eta = qt.etaSeconds { text += String(format: " eta=%.0fs", eta) }
            parts.append(text)
        }
    }
    if let weapons = frame.weapons { parts.append("weapons=\(weapons.weapons.count)") }
    if frame.turret != nil { parts.append("turret") }
    return parts.joined(separator: " ")
}

let options = parse()

let source: any TelemetrySource
if let replay = options.replay {
    do {
        source = try CaptureReplayer(contentsOf: URL(fileURLWithPath: replay), loops: false)
    } catch {
        print("Can't read \(replay): \(error)")
        exit(1)
    }
} else {
    guard let pasted = options.passphrase else {
        print("Set STAR_TELEMETRY_PASSPHRASE or pass --passphrase.")
        exit(2)
    }
    let passphrase: Passphrase
    do {
        passphrase = try Passphrase(pasted)
    } catch {
        print("Invalid passphrase: \(error)")
        exit(2)
    }
    source = TelemetryClient(endpoint: TelemetryEndpoint(host: options.host, port: options.port), passphrase: passphrase)
}

var writer: CaptureWriter?
if let record = options.record {
    do {
        writer = try CaptureWriter(url: URL(fileURLWithPath: record))
        print("Recording to \(record)")
    } catch {
        print("Can't create \(record): \(error)")
        exit(1)
    }
}

let deadline = options.seconds.map { ContinuousClock.now + .milliseconds(Int64($0 * 1000)) }
var tracker = ContractTracker()
var framesThisSecond = 0
var lastReport = ContinuousClock.now
var latest: TelemetryFrame?
var triggered = false

let consume = Task {
    for await update in source.updates() {
        if let deadline, ContinuousClock.now >= deadline { break }
        switch update {
        case .status(let status):
            print("[status] \(status)")
            if status == .unauthenticated { print(Passphrase.rejectionHint); return }
        case .actions(let actions):
            print("[actions] \(actions.count) available\(actions.isEmpty ? " (is Game Telemetry Actions on?)" : "")")
            for action in actions.prefix(50) {
                print("  \(action.name)  [\(action.category)]\(action.holdable ? " holdable" : "")")
            }
            if let name = options.trigger, !triggered, !actions.isEmpty {
                triggered = true
                let hold = options.holdMs.map { Duration.milliseconds($0) }
                do {
                    let result = try await source.trigger(name, holdFor: hold)
                    print("[trigger] \(name): \(result.status) \(result.message)")
                } catch {
                    print("[trigger] \(name) failed: \(error)")
                }
            }
        case .frame(let frame, let raw):
            framesThisSecond += 1
            latest = frame
            if let writer { try? await writer.append(raw) }
            for event in frame.events { print("[event] \(event) at #\(frame.header.sequence)") }
            if tracker.absorb(frame) {
                if let contract = tracker.current, let details = contract.details {
                    let objective = details.currentObjective.map { " — \($0)" } ?? ""
                    print("[contract] r\(contract.revision) \(details.title) \(details.objectivesCompleted)/\(details.objectivesTotal)\(objective)")
                } else if tracker.current == nil {
                    print("[contract] none")
                }
            }
            if options.verbose { print(describe(frame)) }
            let now = ContinuousClock.now
            if now - lastReport >= .seconds(1) {
                if !options.verbose, let latest { print("[\(framesThisSecond) fps] \(describe(latest))") }
                framesThisSecond = 0
                lastReport = now
            }
        }
    }
}

// Ctrl-C stops cleanly so the capture file is closed.
signal(SIGINT, SIG_IGN)
let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
interrupt.setEventHandler {
    MainActor.assumeIsolated { consume.cancel() }
}
interrupt.resume()

await consume.value
if let writer {
    let count = await writer.frameCount
    try? await writer.close()
    let path = await writer.url.path
    print("Wrote \(count) frames to \(path)")
}
