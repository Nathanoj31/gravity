import Domain
import Testing

/// Skill-Katalog (CA-01): IDs stabil und eindeutig, Stufen als Übungen im Grundkatalog.
struct SkillCatalogTests {
    @Test func stageIDsAndNamesAreUnique() {
        let stages = SkillCatalog.all.flatMap(\.stages)
        #expect(Set(stages.map(\.id)).count == stages.count)
        #expect(Set(stages.map { TextSearch.normalized($0.name) }).count == stages.count)
        #expect(Set(SkillCatalog.all.map(\.id)).count == SkillCatalog.all.count)
    }

    @Test func everyStageExerciseIsInTheBuiltInCatalog() {
        let names = Set(BuiltInExerciseCatalog.all.map { TextSearch.normalized($0.trimmedName) })
        for stage in SkillCatalog.all.flatMap(\.stages) {
            #expect(names.contains(TextSearch.normalized(stage.name)), "\(stage.name) fehlt")
        }
        #expect(Set(BuiltInExerciseCatalog.all.map { TextSearch.normalized($0.trimmedName) }).count == BuiltInExerciseCatalog.all.count)
    }

    @Test func holdStagesAreDurationExercises() {
        for stage in SkillCatalog.all.flatMap(\.stages) {
            if case .hold = stage.goal.metric {
                #expect(stage.exercise.kind == .duration, "\(stage.name)")
            }
        }
        #expect(SkillCatalog.stage(withID: "planche.tuck")?.index == 1)
        #expect(SkillCatalog.stage(withID: "gibt.es.nicht") == nil)
    }
}
