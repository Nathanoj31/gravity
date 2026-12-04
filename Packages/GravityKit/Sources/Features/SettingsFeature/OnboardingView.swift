import DesignSystem
import HealthService
import NotificationService
import Persistence
import SwiftUI

/// Einstieg beim ersten Start (SE-06): Einheiten, Körpergewicht, Apple Health, Mitteilungen
/// und optional der Import aus Health. Jeder Schritt lässt sich überspringen.
public struct OnboardingView: View {
    public static let completedKey = "onboarding.completed"

    private let health: HealthSyncManager
    private let bodyMeasurements: any BodyMeasurementRepository
    private let notifications: any NotificationScheduling
    /// Aus den Einstellungen erneut gestartet: lässt sich jederzeit schließen.
    private let isReplay: Bool
    private let onFinish: @MainActor () -> Void

    @AppStorage(GravityUnits.weightKey) private var weightUnit = WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DistanceUnit.kilometers
    @State private var step = Step.welcome
    @State private var bodyWeight: Double?
    @State private var isWorking = false
    @State private var importText: String?

    private enum Step: Int, CaseIterable {
        case welcome, units, bodyWeight, health, notifications, done
    }

    public init(
        health: HealthSyncManager,
        bodyMeasurements: any BodyMeasurementRepository,
        notifications: any NotificationScheduling,
        isReplay: Bool = false,
        onFinish: @escaping @MainActor () -> Void
    ) {
        self.health = health
        self.bodyMeasurements = bodyMeasurements
        self.notifications = notifications
        self.isReplay = isReplay
        self.onFinish = onFinish
    }

    public var body: some View {
        VStack(spacing: GravitySpacing.large) {
            HStack(spacing: GravitySpacing.small) {
                ProgressView(value: Double(step.rawValue), total: Double(Step.allCases.count - 1))
                    .tint(GravityColor.accent)
                if isReplay {
                    Button("Schließen", systemImage: "xmark") { onFinish() }
                        .labelStyle(.iconOnly)
                        .font(.headline)
                        .foregroundStyle(GravityColor.textSecondary)
                        .padding(GravitySpacing.xSmall)
                        .background(GravityColor.surface, in: .circle)
                }
            }
            Spacer(minLength: 0)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            buttons
        }
        .padding(GravitySpacing.large)
        .background(GravityColor.background)
        .animation(.default, value: step)
        .gravityTheme()
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome:
            page(
                "Willkommen bei Gravity",
                systemImage: "dumbbell.fill",
                text: "Kraft, Cardio und Körpergewicht in einer App. Ein paar Fragen, dann geht’s los."
            )
        case .units:
            page("Einheiten", systemImage: "ruler", text: "Du kannst das später in den Einstellungen ändern.")
            Picker("Gewicht", selection: $weightUnit) {
                ForEach(WeightUnit.allCases) { Text($0.symbol).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Distanz", selection: $distanceUnit) {
                ForEach(DistanceUnit.allCases) { Text($0.symbol).tag($0) }
            }
            .pickerStyle(.segmented)
        case .bodyWeight:
            page("Körpergewicht", systemImage: "scalemass", text: "Für Bodyweight-Übungen und deinen Gewichtsverlauf. Optional.")
            HStack {
                TextField("Gewicht", value: $bodyWeight, format: .number.locale(GravityFormat.locale))
                    .keyboardType(.decimalPad)
                    .font(.title.weight(.semibold))
                    .monospacedDigit()
                Text(weightUnit.symbol).foregroundStyle(GravityColor.textSecondary)
            }
            .padding(GravitySpacing.medium)
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        case .health:
            page(
                "Apple Health",
                systemImage: "heart.fill",
                text: """
                Gravity schreibt Trainings und Körperwerte nach Health und liest Gewicht und Herzfrequenz. \
                Ohne Freigabe funktioniert alles andere genauso.
                """
            )
        case .notifications:
            page("Mitteilungen", systemImage: "bell.badge.fill", text: "Damit du das Pausenende auch bei gesperrtem iPhone mitbekommst.")
        case .done:
            page("Alles bereit", systemImage: "checkmark.seal.fill", text: "Du kannst jetzt dein erstes Training starten.")
            if health.isEnabled {
                Button("Vergangene Trainings aus Health importieren", systemImage: "square.and.arrow.down") {
                    runImport()
                }
                .disabled(isWorking || importText != nil)
            }
            if let importText {
                Text(importText).font(.footnote).foregroundStyle(GravityColor.textSecondary)
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: GravitySpacing.small) {
            Button {
                Task { await advance() }
            } label: {
                HStack {
                    Text(primaryTitle).frame(maxWidth: .infinity)
                    if isWorking { ProgressView() }
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isWorking)
            if step == .bodyWeight || step == .health || step == .notifications {
                Button("Überspringen") { next() }
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .font(.headline)
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: String(localized: "Los geht’s")
        case .health: String(localized: "Health verbinden")
        case .notifications: String(localized: "Mitteilungen erlauben")
        case .done: String(localized: "Fertig")
        case .units, .bodyWeight: String(localized: "Weiter")
        }
    }

    private func page(_ title: String, systemImage: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Image(systemName: systemImage)
                .font(.system(size: 44))
                .foregroundStyle(GravityColor.accent)
            Text(title).font(.largeTitle.bold())
            Text(text).foregroundStyle(GravityColor.textSecondary)
        }
    }

    private func advance() async {
        isWorking = true
        defer { isWorking = false }
        switch step {
        case .bodyWeight:
            if let bodyWeight, bodyWeight > 0 {
                _ = try? bodyMeasurements.add(.bodyWeight, value: bodyWeight / weightUnit.perKilogram, at: .now)
            }
        case .health:
            if health.isAvailable { await health.enable() }
        case .notifications:
            await notifications.requestAuthorization()
        case .done:
            UserDefaults.standard.set(true, forKey: Self.completedKey)
            onFinish()
            return
        case .welcome, .units:
            break
        }
        next()
    }

    private func next() {
        if let following = Step(rawValue: step.rawValue + 1) { step = following }
    }

    private func runImport() {
        isWorking = true
        Task {
            defer { isWorking = false }
            let since = Calendar.current.date(byAdding: .year, value: -1, to: .now) ?? .distantPast
            if let result = try? await health.importHistory(since: since) {
                importText = HealthImportButton.describe(result)
            } else {
                importText = String(localized: "Import nicht möglich. Du kannst ihn später in den Einstellungen wiederholen.")
            }
        }
    }
}
