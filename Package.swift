// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription
import CompilerPluginSupport

let package = Package(
    name: "Reactor",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15)
    ],
    products: [
        .library(
            name: "Reactor",
            targets: ["Reactor"]
        ),
        .library(
            name: "LegacyReactor",
            targets: ["LegacyReactor"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "603.0.0" ..< "603.0.2"),
        .package(url: "https://github.com/CombineCommunity/CombineExt.git", from: "1.8.1"),
        .package(url: "https://github.com/apple/swift-async-algorithms.git", .upToNextMajor(from: "1.0.0")),
        .package(url: "https://github.com/apple/swift-collections.git", .upToNextMajor(from: "1.1.3"))
    ],
    targets: [
        .target(
            name: "Reactor",
            dependencies: [
                .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
                .product(name: "Collections", package: "swift-collections"),
                .target(name: "ReactorMacros")
            ],
            path: "./Sources/Reactor",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "LegacyReactor",
            dependencies: [
                .product(name: "CombineExt", package: "CombineExt")
            ],
            path: "./Sources/LegacyReactor",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .macro(
            name: "ReactorMacros",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax")
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "ReactorMacrosTests",
            dependencies: [
                .target(name: "ReactorMacros"),
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax")
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "ReactorTests",
            dependencies: ["Reactor"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)
