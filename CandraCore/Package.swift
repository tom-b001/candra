// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CandraCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CandraCore", targets: ["CandraCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "602.0.0"),
    ],
    targets: [
        .target(name: "CandraCore"),
        .testTarget(
            name: "CandraCoreTests", dependencies: ["CandraCore"], resources: [.copy("Fixtures")]),

        // Acceptance: specs → DSL → driver → CandraCore. Specs see only the DSL.
        .target(name: "CandraDriver", dependencies: ["CandraCore"], path: "Tests/CandraDriver"),
        .target(name: "CandraDSL", dependencies: ["CandraDriver"], path: "Tests/CandraDSL"),
        .testTarget(name: "CandraSpecs", dependencies: ["CandraDSL"]),
        .testTarget(
            name: "CandraSpecLint",
            dependencies: [
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(name: "CandraDriverTests", dependencies: ["CandraDriver"]),
    ]
)
