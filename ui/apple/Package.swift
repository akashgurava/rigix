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
        .library(
            name: "RigixUI",
            targets: ["RigixUI"]
        ),
        .executable(
            name: "RigixApp",
            targets: ["RigixApp"]
        ),
        .executable(
            name: "RigixCoreChecks",
            targets: ["RigixCoreChecks"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-http-types", from: "1.9.0"),
        .package(url: "https://github.com/apple/swift-openapi-generator", from: "1.14.4"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.13.4"),
        .package(url: "https://github.com/apple/swift-openapi-urlsession", from: "1.4.0"),
    ],
    targets: [
        .target(
            name: "RigixCore",
            dependencies: [
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
            ],
            plugins: [
                .plugin(name: "OpenAPIGenerator", package: "swift-openapi-generator"),
            ]
        ),
        .target(
            name: "RigixUI",
            dependencies: [
                "RigixCore",
            ]
        ),
        .executableTarget(
            name: "RigixApp",
            dependencies: [
                "RigixCore",
                "RigixUI",
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ],
            exclude: [
                "Info.plist",
            ]
        ),
        .executableTarget(
            name: "RigixCoreChecks",
            dependencies: [
                "RigixCore",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ]
        ),
        .testTarget(
            name: "RigixCoreTests",
            dependencies: [
                "RigixCore",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime"),
                .product(name: "OpenAPIURLSession", package: "swift-openapi-urlsession"),
            ]
        ),
    ]
)
