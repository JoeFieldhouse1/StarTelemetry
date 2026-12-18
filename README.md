# StarTelemetry

A Swift package for reading live telemetry from your own Star Citizen game client over its
gRPC telemetry service, for iOS 18+ and macOS 15+.

> Unofficial and independent. Not endorsed or supported by Roberts Space Industries or
> Cloud Imperium Games. Built on the Star Citizen SDK under the Star Citizen Developer Terms and
> Licence (see `Protos/sc-5.0.4/LICENSE`): free, non-commercial, Star Citizen only.

## Layout

| Path | Contents |
|---|---|
| `Protos/sc-5.0.4/` | The SDK's `.proto` files, pinned to SDK tag `sc-5.0.4`, with its licence. |
| `Sources/StarTelemetryProto/Generated/` | Swift generated from the protos. Committed; rebuild with `Scripts/generate-protos.sh`. |
| `Sources/StarTelemetry/` | The public API: `TelemetryClient`, models, `TelemetryStore`, capture/replay. |
| `Sources/StarTelemetryCLI/` | `star-telemetry-cli`, a command-line test harness. |
| `Tests/StarTelemetryTests/` | Unit tests, plus mock-server tests. `Fixtures/scenario.pb` is a 90 s scripted session. |
| `Tools/mock-server/` | Rust wrapper around the SDK's mock server, on a fixed port. |

## First-time setup (Mac)

```sh
brew install protobuf            # protoc, for code generation
Scripts/generate-protos.sh       # builds the Swift protoc plugins, writes Generated/
swift build
swift test
```

## Using it

```swift
import StarTelemetry

let client = TelemetryClient(
    endpoint: TelemetryEndpoint(host: "192.168.1.20"),   // the gaming PC
    passphrase: try Passphrase(pastedFromGame)
)
let store = TelemetryStore(source: client)   // @Observable, @MainActor
store.start()

// SwiftUI: read store.status, store.frame, store.contract, store.events, store.actions.
// Previews and tests: TelemetryStore(source: try CaptureReplayer(contentsOf: url))
```

Mapping rules: a sub-frame the game didn't send is `nil`; enum `UNSPECIFIED` is `nil`; enum values
newer than this build are `.unrecognized(raw)`; fields the SDK treats as "zero means unknown"
(names, ids, the UEC balance, some enums) are `nil` when zero or empty.

## In the game

Options > Comms, FOIP, VR & Head Tracking:

- **Game Telemetry**: Yes.
- **Local Services Access**: External, so the iPhone or iPad can connect. The connection is
  not encrypted: use this only on a network you trust.
- **Game Telemetry Passphrase**: copy it into the app.
- **Game Telemetry Actions**: Yes, only if you want to trigger game actions.

Windows Firewall must allow the game to accept incoming connections on private networks.

## Without the game

```sh
cd Tools/mock-server
cargo run --release                                  # 127.0.0.1:2942, passphrase "test-passphrase"
cargo run --release -- --bind 0.0.0.0                # reachable from an iPhone on the same network
cargo run --release -- --replay ~/session.pb         # serve a capture you recorded

# in another terminal
STAR_TELEMETRY_PASSPHRASE=test-passphrase swift run star-telemetry-cli
STAR_TELEMETRY_MOCK_PORT=2942 swift test             # also runs the mock-server tests
```

The iOS Simulator shares the Mac's network, so an app in the Simulator reaches the mock at
`127.0.0.1:2942`.

## Licence obligations that affect apps (summary, not legal advice)

- Free only: no fees, ads, paywalls or sponsorship.
- Send game actions only when the player deliberately triggers them. Telemetry may update the
  display but must never trigger an action.
- Keep telemetry on the player's device: don't upload captures or sync them to iCloud.
- Explain what the app does and how it uses data before install; give a support and privacy contact.
- Use your own name and artwork; no CIG art or logos.

## Updating to a new SDK release

1. Copy `crates/sc-telemetry-proto/proto/` from the new SDK tag into `Protos/<tag>/`, with its
   `LICENSE`, `NOTICE` and `SDK_VERSION.md`.
2. Change the tag in `Tools/mock-server/Cargo.toml`.
3. Run `Scripts/generate-protos.sh <tag>`, then fix `Sources/StarTelemetry/Mapping/` until it builds.
4. Regenerate the fixture: `cargo run --release -- --interval-ms 200 --write-capture ../../Tests/StarTelemetryTests/Fixtures/scenario.pb`.
