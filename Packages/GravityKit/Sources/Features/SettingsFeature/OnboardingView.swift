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
                progress
                if isReplay {
                    Button("Schließen", systemImage: "xmark") { onFinish() }
                        .labelStyle(.iconOnly)
                        .font(.gravity(.headline))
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
        .background {
            // Heller Kopf wie bei den Detailansichten, der weich in den Hintergrund übergeht.
            VStack(spacing: 0) {
                HeroBackground().frame(height: 360)
                GravityColor.background
            }
            .ignoresSafeArea()
        }
        .animation(.default, value: step)
        .gravityTheme()
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome:
            OnboardingIllustration(kind: .logging)
            page(
                "Willkommen bei Gravity",
                systemImage: "dumbbell.fill",
                text: "Kraft, Cardio und Körpergewicht in einer App. Ein paar Fragen, dann geht’s los."
            )
        case .units:
            page("Einheiten", systemImage: "ruler", text: "Du kannst das später in den Einstellungen ändern.")
            GravityPanel {
                PanelItem("Gewicht", systemImage: "scalemass.fill", tint: GravityColor.strength) {
                    Picker("Gewicht", selection: $weightUnit) {
                        ForEach(WeightUnit.allCases) { Text($0.symbol).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                PanelItem("Distanz", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", tint: GravityColor.cardio) {
                    Picker("Distanz", selection: $distanceUnit) {
                        ForEach(DistanceUnit.allCases) { Text($0.symbol).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
        case .bodyWeight:
            page("Körpergewicht", systemImage: "scalemass", text: "Für Bodyweight-Übungen und deinen Gewichtsverlauf. Optional.")
            HStack {
                TextField("Gewicht", value: $bodyWeight, format: .number.locale(GravityFormat.locale))
                    .keyboardType(.decimalPad)
                    .font(.gravity(.title, weight: .semibold))
                    .monospacedDigit()
                Text(weightUnit.symbol).foregroundStyle(GravityColor.textSecondary)
            }
            .padding(GravitySpacing.medium)
            .panelSurface()
        case .health:
            OnboardingIllustration(kind: .health)
            page(
                "Apple Health",
                systemImage: "heart.fill",
                text: """
                Gravity schreibt Trainings und Körperwerte nach Health und liest Gewicht und Herzfrequenz. \
                Ohne Freigabe funktioniert alles andere genauso.
                """
            )
        case .notifications:
            OnboardingIllustration(kind: .notification)
            page("Mitteilungen", systemImage: "bell.badge.fill", text: "Damit du das Pausenende auch bei gesperrtem iPhone mitbekommst.")
        case .done:
            OnboardingIllustration(kind: .ready)
            page("Alles bereit", systemImage: "checkmark.seal.fill", text: "Du kannst jetzt dein erstes Training starten.")
            if health.isEnabled {
                GravityPanel {
                    PanelButtonRow(
                        title: String(localized: "Vergangene Trainings aus Health importieren"),
                        subtitle: importText,
                        systemImage: "square.and.arrow.down",
                        tint: Color(hex: 0xFF375F),
                        isWorking: isWorking
                    ) {
                        runImport()
                    }
                    .disabled(importText != nil)
                }
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: GravitySpacing.small) {
            PrimaryActionButton(primaryTitle, isWorking: isWorking) {
                Task { await advance() }
            }
            if step == .bodyWeight || step == .health || step == .notifications {
                PrimaryActionButton(String(localized: "Überspringen"), isProminent: false) { next() }
            }
        }
    }

    /// Fortschritt als Reihe kurzer Balken, erledigte in der Akzentfarbe.
    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases.dropLast(), id: \.rawValue) { item in
                Capsule()
                    .fill(item.rawValue < step.rawValue ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.surfaceElevated))
                    .frame(height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Schritt \(step.rawValue + 1) von \(Step.allCases.count)")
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
                .font(.gravity(size: 30, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 68, height: 68)
                .background(GravityColor.accent.gradient, in: .rect(cornerRadius: 20, style: .continuous))
                .padding(.bottom, GravitySpacing.xSmall)
                .accessibilityHidden(true)
            Text(title)
                .font(.gravity(.largeTitle, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
            Text(text)
                .font(.gravity(.body))
                .foregroundStyle(GravityColor.textSecondary)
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
