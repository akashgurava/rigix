// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RigixApple",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "RigixCore",
            targets: ["RigixCore"]
        ),
        .executable(
            name: "RigixCoreChecks",
            targets: ["RigixCoreChecks"]
        ),
    ],
    targets: [
        .target(
            name: "RigixCore",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"]),
            ]
        ),
        .executableTarget(
            name: "RigixCoreChecks",
            dependencies: ["RigixCore"],
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"]),
            ]
        ),
    ]
)
