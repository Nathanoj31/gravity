// swift-tools-version: 6.2
//
// GravityKit bündelt den gesamten App-Code außer dem schlanken App-Target.
// Die Abhängigkeitsregeln aus docs/architecture.md (Abschnitt 2.1) werden hier
// über die Target-Abhängigkeiten erzwungen: Ein Verstoß kompiliert nicht.
//
//   Domain       hängt von nichts ab
//   Persistence  → Domain
//   DesignSystem → Domain
//   Features     → Domain, Persistence, DesignSystem (nie andere Features)

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
]

// MARK: - Kern-Module

let coreTargets: [Target] = [
    .target(
        name: "Domain",
        swiftSettings: swiftSettings
    ),
    .target(
        name: "Persistence",
        dependencies: ["Domain"],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "DesignSystem",
        dependencies: ["Domain"],
        swiftSettings: swiftSettings
    ),
]

// MARK: - Features

/// Ein Feature darf Domain, Persistence und DesignSystem nutzen, aber kein anderes Feature.
/// Navigation zwischen Features läuft über den AppRouter im App-Target.
let featureNames = [
    "HomeFeature",
    "PlansFeature",
    "HistoryFeature",
    "BodyFeature",
    "SearchFeature",
    "SettingsFeature",
]

let featureTargets: [Target] = featureNames.map { name in
    .target(
        name: name,
        dependencies: ["Domain", "Persistence", "DesignSystem"],
        path: "Sources/Features/\(name)",
        swiftSettings: swiftSettings
    )
}

// MARK: - Tests

let testTargets: [Target] = [
    .testTarget(name: "DomainTests", dependencies: ["Domain"], swiftSettings: swiftSettings),
    .testTarget(name: "PersistenceTests", dependencies: ["Domain", "Persistence"], swiftSettings: swiftSettings),
    .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem"], swiftSettings: swiftSettings),
]

// MARK: - Package

let libraryNames = ["Domain", "Persistence", "DesignSystem"] + featureNames

let package = Package(
    name: "GravityKit",
    defaultLocalization: "de",
    platforms: [.iOS(.v26)],
    products: libraryNames.map { .library(name: $0, targets: [$0]) },
    targets: coreTargets + featureTargets + testTargets
)
