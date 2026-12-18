// swift-tools-version: 6.0
//
// StarTelemetry: a Swift client for the Star Citizen game telemetry service.
// Unofficial and independent; not endorsed or supported by RSI or Cloud Imperium Games.

import PackageDescription

let package = Package(
    name: "StarTelemetry",
    platforms: [
        // gRPC Swift 2 needs iOS 18 / macOS 15.
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "StarTelemetry", targets: ["StarTelemetry"]),
        .library(name: "StarTelemetryProto", targets: ["StarTelemetryProto"]),
        .executable(name: "star-telemetry-cli", targets: ["StarTelemetryCLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/grpc/grpc-swift-2.git", from: "2.0.0"),
        .package(url: "https://github.com/grpc/grpc-swift-nio-transport.git", from: "2.0.0"),
        .package(url: "https://github.com/grpc/grpc-swift-protobuf.git", from: "2.0.0"),
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.28.0"),
    ],
    targets: [
        // Generated from Protos/<sdk-tag>/ by Scripts/generate-protos.sh. Do not edit by hand.
        .target(
            name: "StarTelemetryProto",
            dependencies: [
                .product(name: "GRPCCore", package: "grpc-swift-2"),
                .product(name: "GRPCProtobuf", package: "grpc-swift-protobuf"),
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
            ]
        ),
        .target(
            name: "StarTelemetry",
            dependencies: [
                "StarTelemetryProto",
                .product(name: "GRPCCore", package: "grpc-swift-2"),
                .product(name: "GRPCNIOTransportHTTP2", package: "grpc-swift-nio-transport"),
                .product(name: "GRPCProtobuf", package: "grpc-swift-protobuf"),
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
            ]
        ),
        .executableTarget(
            name: "StarTelemetryCLI",
            dependencies: ["StarTelemetry"]
        ),
        .testTarget(
            name: "StarTelemetryTests",
            dependencies: [
                "StarTelemetry",
                "StarTelemetryProto",
            ],
            resources: [.copy("Fixtures")]
        ),
    ]
)
