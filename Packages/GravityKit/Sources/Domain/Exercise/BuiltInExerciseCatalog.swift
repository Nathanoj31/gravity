/// Mitgelieferte Übungen (EX-02): Grundliste, große Bibliothek (`library`) und Skill-Stufen.
///
/// Neue Einträge ergänzen und `version` erhöhen; beim nächsten Start werden nur fehlende
/// Übungen (nach Name) angelegt. Technik-Hinweise stehen in `ExerciseGuide`.
/// Version 2: Stufen-Übungen der Skill-Progressionen (`SkillCatalog`, CA-01).
/// Version 3: große Bibliothek mit rund 200 Übungen (Gym und Calisthenics).
public enum BuiltInExerciseCatalog {
    public static let version = 3

    public static let all: [ExerciseDraft] = {
        let base = chest + back + shoulders + arms + legs + core + cardio + library
        let names = Set(base.map { TextSearch.normalized($0.trimmedName) })
        // Skill-Stufen wie „Klimmzüge“ oder „Dips“ gibt es schon in der Grundliste: nicht doppelt anlegen.
        let skills = SkillCatalog.stageExercises.filter { !names.contains(TextSearch.normalized($0.trimmedName)) }
        return base + skills
    }()

    private static let chest: [ExerciseDraft] = [
        entry("Bankdrücken", .barbell, primary: [.chest], secondary: [.triceps, .frontDelts], rest: 180),
        entry("Schrägbankdrücken Kurzhantel", .dumbbell, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 150),
        entry("Butterfly", .machine, primary: [.chest], secondary: [.frontDelts], rest: 90),
        entry("Kabelzug-Flys", .cable, primary: [.chest], rest: 90),
        entry("Dips", .bodyweight, kind: .weightedBodyweight, primary: [.chest, .triceps], secondary: [.frontDelts], rest: 150),
        entry("Liegestütze", .bodyweight, kind: .bodyweight, primary: [.chest], secondary: [.triceps, .frontDelts], rest: 90),
    ]

    private static let back: [ExerciseDraft] = [
        entry("Klimmzüge", .bodyweight, kind: .weightedBodyweight, primary: [.lats], secondary: [.biceps, .upperBack], rest: 150),
        entry("Klimmzüge mit Unterstützung", .machine, kind: .assistedBodyweight, primary: [.lats], secondary: [.biceps], rest: 120),
        entry("Latziehen", .cable, primary: [.lats], secondary: [.biceps, .upperBack], rest: 120),
        entry("Langhantelrudern", .barbell, primary: [.upperBack, .lats], secondary: [.biceps, .rearDelts], rest: 150),
        entry("Kabelrudern sitzend", .cable, primary: [.upperBack, .lats], secondary: [.biceps], rest: 120),
        entry("Einarmiges Kurzhantelrudern", .dumbbell, unilateral: true, primary: [.lats, .upperBack], secondary: [.biceps], rest: 90),
        entry("Kreuzheben", .barbell, primary: [.hamstrings, .glutes, .lowerBack], secondary: [.upperBack, .forearms], rest: 180),
        entry("Rückenstrecker", .bodyweight, kind: .bodyweight, primary: [.lowerBack], secondary: [.glutes, .hamstrings], rest: 90),
    ]

    private static let shoulders: [ExerciseDraft] = [
        entry("Schulterdrücken Kurzhantel", .dumbbell, primary: [.frontDelts], secondary: [.sideDelts, .triceps], rest: 150),
        entry("Seitheben", .dumbbell, primary: [.sideDelts], rest: 90),
        entry("Reverse Butterfly", .machine, primary: [.rearDelts], secondary: [.upperBack], rest: 90),
        entry("Face Pulls", .cable, primary: [.rearDelts], secondary: [.upperBack], rest: 90),
    ]

    private static let arms: [ExerciseDraft] = [
        entry("Langhantel-Curls", .barbell, primary: [.biceps], secondary: [.forearms], rest: 90),
        entry("Kurzhantel-Curls", .dumbbell, unilateral: true, primary: [.biceps], secondary: [.forearms], rest: 90),
        entry("Hammer-Curls", .dumbbell, primary: [.biceps, .forearms], rest: 90),
        entry("Trizepsdrücken am Kabel", .cable, primary: [.triceps], rest: 90),
        entry("French Press", .barbell, primary: [.triceps], rest: 90),
    ]

    private static let legs: [ExerciseDraft] = [
        entry("Kniebeugen", .barbell, primary: [.quads, .glutes], secondary: [.adductors, .lowerBack], rest: 180),
        entry("Beinpresse", .plateLoaded, primary: [.quads, .glutes], secondary: [.adductors], rest: 150),
        entry("Rumänisches Kreuzheben", .barbell, primary: [.hamstrings, .glutes], secondary: [.lowerBack], rest: 150),
        entry("Beinstrecker", .machine, primary: [.quads], rest: 90),
        entry("Beinbeuger liegend", .machine, primary: [.hamstrings], rest: 90),
        entry("Bulgarian Split Squats", .dumbbell, unilateral: true, primary: [.quads, .glutes], secondary: [.adductors], rest: 120),
        entry("Hip Thrust", .barbell, primary: [.glutes], secondary: [.hamstrings], rest: 120),
        entry("Wadenheben stehend", .machine, primary: [.calves], rest: 60),
        entry("Adduktoren-Maschine", .machine, primary: [.adductors], rest: 60),
        entry("Abduktoren-Maschine", .machine, primary: [.abductors], rest: 60),
    ]

    private static let core: [ExerciseDraft] = [
        entry("Plank", .bodyweight, kind: .duration, primary: [.abs], rest: 60),
        entry("Crunches am Kabel", .cable, primary: [.abs], rest: 60),
        entry("Beinheben hängend", .bodyweight, kind: .bodyweight, primary: [.abs], rest: 60),
    ]

    private static let cardio: [ExerciseDraft] = [
        entry("Laufband", .cardioMachine, kind: .cardio),
        entry("Crosstrainer", .cardioMachine, kind: .cardio),
        entry("Rudergerät", .cardioMachine, kind: .cardio, primary: [.upperBack], secondary: [.quads]),
        entry("Fahrrad-Ergometer", .cardioMachine, kind: .cardio),
        entry("Stepper", .cardioMachine, kind: .cardio),
    ]

    static func entry(
        _ name: String,
        _ equipment: Equipment,
        kind: ExerciseKind = .weightReps,
        unilateral: Bool = false,
        primary: Set<MuscleGroup> = [],
        secondary: Set<MuscleGroup> = [],
        rest: Int? = nil
    ) -> ExerciseDraft {
        ExerciseDraft(
            name: name,
            kind: kind,
            equipment: equipment,
            isUnilateral: unilateral,
            primaryMuscles: primary,
            secondaryMuscles: secondary,
            restSeconds: rest
        )
    }
}
