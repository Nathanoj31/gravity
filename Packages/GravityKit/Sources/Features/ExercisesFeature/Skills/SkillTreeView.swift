import Analytics
import DesignSystem
import Domain
import Persistence
import ProgressionEngine
import SwiftData
import SwiftUI

/// Skill-Baum (CA-05): alle Calisthenics-Skills als Sternbilder nach Bereich, dazu Max-Tests (CA-09).
///
/// Jeder Skill zeigt seine Stufen als Kette von Sternen; erreichte leuchten in der Akzentfarbe, die
/// aktuelle Stufe hat einen Fortschrittsring. Ein Tipp öffnet die Stufen mit Ziel und Bestwert.
public struct SkillTreeView: View {
    private let repository: any ExerciseRepository
    private let canStartMaxTest: Bool
    private let onStartMaxTest: @MainActor () -> Void

    @Query(GravityQueries.activeExercises) private var exercises: [Exercise]

    public init(repository: any ExerciseRepository, canStartMaxTest: Bool, onStartMaxTest: @escaping @MainActor () -> Void) {
        self.repository = repository
        self.canStartMaxTest = canStartMaxTest
        self.onStartMaxTest = onStartMaxTest
    }

    public var body: some View {
        let report = SkillReport(exercises: exercises)
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                SkillSummaryHeader(report: report)
                MaxTestPanel(report: MaxTestReport(exercises: exercises), canStart: canStartMaxTest, onStart: onStartMaxTest)
                ForEach(SkillCategory.allCases, id: \.self) { category in
                    categorySection(category, skills: report.skills.filter { $0.skill.category == category })
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.top, GravitySpacing.xSmall)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .floatingControlsInset()
        .background {
            ZStack {
                GravityColor.background
                StarField()
            }
            .ignoresSafeArea()
        }
        .navigationTitle("Skills")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: SkillRoute.self) { route in
            switch route {
            case .skill(let id):
                SkillDetailView(skillID: id)
            }
        }
        .navigationDestination(for: ExerciseRoute.self) { route in
            if case .detail(let id) = route, let exercise = exercises.first(where: { $0.id == id }) {
                ExerciseDetailView(exercise: exercise, repository: repository)
            }
        }
    }

    private func categorySection(_ category: SkillCategory, skills: [SkillProgress]) -> some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Label(category.displayName, systemImage: SkillText.symbol(category))
                .font(GravityFont.sectionTitle)
                .foregroundStyle(GravityColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(skills) { progress in
                NavigationLink(value: SkillRoute.skill(progress.skill.id)) {
                    SkillCard(progress: progress)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Ziele innerhalb des Skill-Baums.
enum SkillRoute: Hashable {
    case skill(String)
}

/// Kopf: geschaffte Stufen insgesamt und die zuletzt freigeschaltete Stufe.
private struct SkillSummaryHeader: View {
    let report: SkillReport

    var body: some View {
        let total = report.skills.reduce(0) { $0 + $1.stages.count }
        let achieved = report.skills.reduce(0) { $0 + $1.achievedCount }
        let recent = report.skills.compactMap { progress in progress.recentlyAchieved().map { (progress, $0) } }.first
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xxSmall) {
                Text("\(achieved)")
                    .font(GravityFont.heroValue)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
                Text("von \(total) Stufen")
                    .font(GravityFont.heroUnit)
                    .foregroundStyle(GravityColor.textSecondary)
            }
            if let recent {
                Label(nextStepText(progress: recent.0, achieved: recent.1), systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.highlight)
            } else {
                Text("Erreichst du das Ziel einer Stufe in einem Training, leuchtet ihr Stern.")
                    .font(.subheadline)
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
    }

    private func nextStepText(progress: SkillProgress, achieved: SkillStage) -> String {
        guard let index = progress.currentIndex else {
            return String(localized: "\(progress.skill.name) gemeistert!")
        }
        return String(localized: "\(achieved.name) geschafft: bereit für \(progress.stages[index].stage.name)")
    }
}

/// Karte eines Skills: Name, Stufe, Sternbild und die aktuelle Stufe mit Ziel und Bestwert.
private struct SkillCard: View {
    let progress: SkillProgress

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack {
                Text(progress.skill.name)
                    .font(.headline)
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer()
                Text(stepText)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(progress.isMastered ? GravityColor.highlight : GravityColor.textSecondary)
                PanelChevron()
            }
            SkillConstellation(progress: progress)
            if let index = progress.currentIndex {
                let current = progress.stages[index]
                VStack(alignment: .leading, spacing: 2) {
                    Text(current.stage.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(detail(for: current))
                        .font(.footnote)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
        }
        .padding(GravitySpacing.medium)
        .panelSurface(fill: GravityColor.surface.opacity(0.92))
        .accessibilityElement(children: .combine)
    }

    private var stepText: String {
        if progress.isMastered { return String(localized: "Gemeistert") }
        return String(localized: "Stufe \((progress.currentIndex ?? 0) + 1) von \(progress.stages.count)")
    }

    private func detail(for stage: SkillStageProgress) -> String {
        let goal = String(localized: "Ziel \(SkillText.goal(stage.stage.goal))")
        guard let best = SkillText.best(stage) else { return goal }
        return String(localized: "\(goal) · Bestwert \(best)")
    }
}
