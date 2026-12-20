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
    dependencies: [
        .package(url: "https://github.com/apple/swift-openapi-generator", from: "1.14.4"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.13.4"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.4.0"),
    ],
    targets: [
        .target(
            name: "RigixCore",
            dependencies: [
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ],
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"]),
            ],
            plugins: [
                .plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator"),
            ]
        ),
        .executableTarget(
            name: "RigixCoreChecks",
            dependencies: [
                "RigixCore",
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ],
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"]),
            ]
        ),
    ]
)
