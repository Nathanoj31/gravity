// swift-tools-version: 6.2
//
// GravityKit bündelt den gesamten App-Code außer dem schlanken App-Target.
// Die Abhängigkeitsregeln aus docs/architecture.md (Abschnitt 2.1) werden hier
// über die Target-Abhängigkeiten erzwungen: Ein Verstoß kompiliert nicht.
//
//   Domain              hängt von nichts ab
//   Persistence         → Domain
//   DesignSystem        → Domain
//   NotificationService → Domain (Erinnerungs-Regeln), sonst nur Systemframeworks
//   Engines             → Domain (ProgressionEngine und InsightsEngine zusätzlich → StrengthEngine)
//   DataTransfer        → Domain, Persistence
//   HealthService       → Domain, Persistence (HealthKit nur hier)
//   GymOccupancyService → (nur Foundation; inoffizielle Website-Schnittstelle bleibt hier isoliert)
//   LocationService     → (nur Systemframeworks; Check-in-Erinnerung)
//   LiveActivityService → (nur Systemframeworks; wird auch von der Widget-Extension genutzt)
//   HomeWidgetService   → Domain, InsightsEngine (gemeinsamer Stand App ↔ Home-Widget per App Group)
//   MusicService        → Spotify iOS SDK (einzige Fremdabhängigkeit, architecture.md Abschnitt 1)
//   WorkoutSession      → Domain, Persistence, NotificationService (nur das Protokoll), ProgressionEngine
//   Analytics           → Domain, Persistence, Engines (übersetzt Modelle in Engine-Eingaben)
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
        // 3D-Körper aus tools/body-model/generate_body.py; Schrift Sora (SIL OFL 1.1, Resources/Fonts/OFL.txt)
        resources: [.copy("Resources/BodyModel.bin"), .copy("Resources/Fonts")],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "WorkoutSession",
        dependencies: ["Domain", "Persistence", "NotificationService", "ProgressionEngine"],
        swiftSettings: swiftSettings
    ),
    // Verbindung iPhone ↔ Apple Watch (WatchConnectivity). Läuft auf beiden Plattformen, darum nur mit Domain.
    .target(
        name: "WatchLink",
        dependencies: ["Domain"],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "Analytics",
        dependencies: ["Domain", "Persistence", "StrengthEngine", "ProgressionEngine", "RecoveryEngine", "InsightsEngine"],
        swiftSettings: swiftSettings
    ),
]

// MARK: - Engines

/// Reine Rechenlogik ohne SwiftUI und SwiftData (architecture.md, Abschnitt 2.1).
/// Engines hängen von Domain ab; die StrengthEngine (1RM, Bestleistungen) dürfen andere Engines mitnutzen.
let engines: KeyValuePairs<String, [Target.Dependency]> = [
    "StrengthEngine": [],
    "ProgressionEngine": ["StrengthEngine"],
    "RecoveryEngine": [],
    "InsightsEngine": ["StrengthEngine"],
]

let engineNames = engines.map(\.key)

let engineTargets: [Target] = engines.map { name, extraDependencies in
    .target(
        name: name,
        dependencies: ["Domain"] + extraDependencies,
        path: "Sources/Engines/\(name)",
        swiftSettings: swiftSettings
    )
}

// MARK: - Services

/// Systemdienste: je ein Target mit Protokoll, echter Implementierung und Attrappe
/// (architecture.md, Abschnitt 5). Nur der AppContainer erzeugt die echten Implementierungen.
///
/// Abhängigkeiten stehen als Wert hinter dem Namen.
let services: KeyValuePairs<String, [Target.Dependency]> = [
    "NotificationService": ["Domain"],
    "DataTransfer": ["Domain", "Persistence"],
    "HealthService": ["Domain", "Persistence"],
    "GymOccupancyService": [],
    "LocationService": [],
    "LiveActivityService": [],
    "MusicService": [.product(name: "SpotifyiOS", package: "ios-sdk")],
    "HomeWidgetService": ["Domain", "InsightsEngine"],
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
    "HomeFeature": ["Analytics", "InsightsEngine", "StrengthEngine", "ProgressionEngine", "RecoveryEngine", "GymOccupancyService", "NotificationService"],
    "PlansFeature": ["Analytics", "ProgressionEngine"],
    "ExercisesFeature": ["Analytics", "StrengthEngine", "InsightsEngine", "ProgressionEngine"],
    "WorkoutFeature": ["WorkoutSession", "ProgressionEngine", "InsightsEngine", "Analytics", "MusicService", "HealthService"],
    "HistoryFeature": ["Analytics", "InsightsEngine"],
    "BodyFeature": ["Analytics", "RecoveryEngine", "StrengthEngine", "InsightsEngine"],
    "SearchFeature": [],
    "SettingsFeature": [
        "Analytics", "DataTransfer", "HealthService", "GymOccupancyService", "LocationService", "MusicService", "NotificationService", "WorkoutSession",
    ],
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
        dependencies: ["Domain", "Persistence", "NotificationService", "ProgressionEngine", "WorkoutSession"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "EngineTests",
        dependencies: ["Domain"] + engineNames.map { .byName(name: $0) },
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "DataTransferTests",
        dependencies: ["Domain", "Persistence", "DataTransfer"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "AnalyticsTests",
        dependencies: ["Domain", "Persistence", "StrengthEngine", "ProgressionEngine", "InsightsEngine", "Analytics"],
        swiftSettings: swiftSettings
    ),
    .testTarget(name: "WatchLinkTests", dependencies: ["Domain", "WatchLink"], swiftSettings: swiftSettings),
    .testTarget(name: "GymOccupancyServiceTests", dependencies: ["GymOccupancyService"], swiftSettings: swiftSettings),
    .testTarget(name: "HomeWidgetServiceTests", dependencies: ["HomeWidgetService", "InsightsEngine"], swiftSettings: swiftSettings),
    .testTarget(name: "MusicServiceTests", dependencies: ["MusicService"], swiftSettings: swiftSettings),
    .testTarget(name: "NotificationServiceTests", dependencies: ["Domain", "NotificationService"], swiftSettings: swiftSettings),
    .testTarget(
        name: "HealthServiceTests",
        dependencies: ["Domain", "Persistence", "HealthService"],
        swiftSettings: swiftSettings
    ),
]

// MARK: - Package

let libraryNames = ["Domain", "Persistence", "DesignSystem", "WorkoutSession", "Analytics", "WatchLink"] + engineNames + serviceNames + featureNames

let package = Package(
    name: "GravityKit",
    defaultLocalization: "de",
    platforms: [.iOS(.v26), .watchOS(.v26)],
    products: libraryNames.map { .library(name: $0, targets: [$0]) },
    dependencies: [
        .package(url: "https://github.com/spotify/ios-sdk", exact: "5.0.1"),
    ],
    targets: coreTargets + engineTargets + serviceTargets + featureTargets + testTargets
)
