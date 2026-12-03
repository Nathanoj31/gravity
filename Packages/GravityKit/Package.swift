// swift-tools-version: 6.2
//
// GravityKit bündelt den gesamten App-Code außer dem schlanken App-Target.
// Die Abhängigkeitsregeln aus docs/architecture.md (Abschnitt 2.1) werden hier
// über die Target-Abhängigkeiten erzwungen: Ein Verstoß kompiliert nicht.
//
//   Domain              hängt von nichts ab
//   Persistence         → Domain
//   DesignSystem        → Domain
//   NotificationService → (nur Systemframeworks)
//   DataTransfer        → Domain, Persistence
//   WorkoutSession      → Domain, Persistence, NotificationService (nur das Protokoll)
//   Features            → Domain, Persistence, DesignSystem, ggf. WorkoutSession (nie andere Features)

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
    .target(
        name: "WorkoutSession",
        dependencies: ["Domain", "Persistence", "NotificationService"],
        swiftSettings: swiftSettings
    ),
]

// MARK: - Services

/// Systemdienste: je ein Target mit Protokoll, echter Implementierung und Attrappe
/// (architecture.md, Abschnitt 5). Nur der AppContainer erzeugt die echten Implementierungen.
///
/// Abhängigkeiten stehen als Wert hinter dem Namen.
let services: KeyValuePairs<String, [Target.Dependency]> = [
    "NotificationService": [],
    "DataTransfer": ["Domain", "Persistence"],
]

let serviceNames = services.map(\.key)

let serviceTargets: [Target] = services.map { name, dependencies in
    .target(
        name: name,
        dependencies: dependencies,
        path: "Sources/Services/\(name)",
        swiftSettings: swiftSettings
    )
}

// MARK: - Features

/// Ein Feature darf Domain, Persistence und DesignSystem nutzen, aber kein anderes Feature.
/// Navigation zwischen Features läuft über den AppRouter im App-Target.
///
/// Zusätzliche Abhängigkeiten stehen als Wert hinter dem Namen.
let features: KeyValuePairs<String, [Target.Dependency]> = [
    "HomeFeature": [],
    "PlansFeature": [],
    "ExercisesFeature": [],
    "WorkoutFeature": ["WorkoutSession"],
    "HistoryFeature": [],
    "BodyFeature": [],
    "SearchFeature": [],
    "SettingsFeature": ["DataTransfer"],
]

let featureNames = features.map(\.key)

let featureTargets: [Target] = features.map { name, extraDependencies in
    .target(
        name: name,
        dependencies: ["Domain", "Persistence", "DesignSystem"] + extraDependencies,
        path: "Sources/Features/\(name)",
        swiftSettings: swiftSettings
    )
}

// MARK: - Tests

let testTargets: [Target] = [
    .testTarget(name: "DomainTests", dependencies: ["Domain"], swiftSettings: swiftSettings),
    .testTarget(name: "PersistenceTests", dependencies: ["Domain", "Persistence"], swiftSettings: swiftSettings),
    .testTarget(name: "DesignSystemTests", dependencies: ["Domain", "DesignSystem"], swiftSettings: swiftSettings),
    .testTarget(
        name: "WorkoutSessionTests",
        dependencies: ["Domain", "Persistence", "NotificationService", "WorkoutSession"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "DataTransferTests",
        dependencies: ["Domain", "Persistence", "DataTransfer"],
        swiftSettings: swiftSettings
    ),
]

// MARK: - Package

let libraryNames = ["Domain", "Persistence", "DesignSystem", "WorkoutSession"] + serviceNames + featureNames

let package = Package(
    name: "GravityKit",
    defaultLocalization: "de",
    platforms: [.iOS(.v26)],
    products: libraryNames.map { .library(name: $0, targets: [$0]) },
    targets: coreTargets + serviceTargets + featureTargets + testTargets
)
