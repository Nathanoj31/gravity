/// Mitgelieferte Skill-Progressionen (CA-01, CA-05).
///
/// Jede Stufe ist eine Übung; fehlende Übungen legt der Katalog-Abgleich beim Start an, vorhandene
/// (z. B. „Klimmzüge“) werden nur verknüpft. Neue Skills hier ergänzen und
/// `BuiltInExerciseCatalog.version` erhöhen. Stufen-IDs nie ändern, sie stehen in der Datenbank.
public enum SkillCatalog {
    public static let all: [Skill] = [
        pullUp, muscleUp, frontLever, backLever,
        pushUp, dips, planche, handstand,
        lSit, dragonFlag,
        pistol, nordic,
    ]

    /// Stufe mit Skill und Position, z. B. für die Übungsdetailseite.
    public static func stage(withID id: String?) -> (skill: Skill, index: Int)? {
        guard let id else { return nil }
        for skill in all {
            if let index = skill.stages.firstIndex(where: { $0.id == id }) {
                return (skill, index)
            }
        }
        return nil
    }

    /// Alle Stufen-Übungen, für den Katalog-Abgleich.
    public static var stageExercises: [ExerciseDraft] {
        all.flatMap(\.stages).map(\.exercise)
    }

    // MARK: Ziehen

    private static let pullUp = Skill(id: "pullup", name: "Klimmzug", category: .pull, stages: [
        stage("pullup.australian", "Australian Pull-ups", .reps(12), primary: [.upperBack, .lats], secondary: [.biceps]),
        stage("pullup.negative", "Negative Klimmzüge", .reps(5), primary: [.lats], secondary: [.biceps, .upperBack]),
        stage("pullup.full", "Klimmzüge", .reps(8), kind: .weightedBodyweight, primary: [.lats], secondary: [.biceps, .upperBack]),
        stage("pullup.archer", "Archer-Klimmzüge", .reps(5), primary: [.lats], secondary: [.biceps, .upperBack]),
        stage("pullup.oneArm", "Einarmiger Klimmzug", .reps(1, sets: 1), primary: [.lats], secondary: [.biceps, .forearms]),
    ])

    private static let muscleUp = Skill(id: "muscleup", name: "Muscle-up", category: .pull, stages: [
        stage("muscleup.explosive", "Explosive Klimmzüge", .reps(5), primary: [.lats], secondary: [.biceps, .upperBack]),
        stage("muscleup.straightBarDips", "Dips an der geraden Stange", .reps(10), primary: [.triceps, .chest], secondary: [.frontDelts]),
        stage("muscleup.full", "Muscle-up", .reps(3), primary: [.lats, .triceps], secondary: [.chest, .biceps]),
    ])

    private static let frontLever = Skill(id: "frontlever", name: "Front Lever", category: .pull, stages: [
        stage("frontlever.tuck", "Tuck Front Lever", .hold(15), kind: .duration, primary: [.lats], secondary: [.abs]),
        stage("frontlever.advTuck", "Advanced Tuck Front Lever", .hold(12), kind: .duration, primary: [.lats], secondary: [.abs]),
        stage("frontlever.oneLeg", "One-Leg Front Lever", .hold(10), kind: .duration, primary: [.lats], secondary: [.abs]),
        stage("frontlever.straddle", "Straddle Front Lever", .hold(8), kind: .duration, primary: [.lats], secondary: [.abs]),
        stage("frontlever.full", "Front Lever", .hold(5), kind: .duration, primary: [.lats], secondary: [.abs, .rearDelts]),
    ])

    private static let backLever = Skill(id: "backlever", name: "Back Lever", category: .pull, stages: [
        stage("backlever.tuck", "Tuck Back Lever", .hold(15), kind: .duration, primary: [.lats], secondary: [.chest, .biceps]),
        stage("backlever.straddle", "Straddle Back Lever", .hold(10), kind: .duration, primary: [.lats], secondary: [.chest, .biceps]),
        stage("backlever.full", "Back Lever", .hold(8), kind: .duration, primary: [.lats], secondary: [.chest, .biceps]),
    ])

    // MARK: Drücken

    private static let pushUp = Skill(id: "pushup", name: "Liegestütz", category: .push, stages: [
        stage("pushup.full", "Liegestütze", .reps(20), primary: [.chest], secondary: [.triceps, .frontDelts]),
        stage("pushup.diamond", "Diamond-Liegestütze", .reps(12), primary: [.triceps, .chest], secondary: [.frontDelts]),
        stage("pushup.archer", "Archer-Liegestütze", .reps(8), primary: [.chest], secondary: [.triceps, .frontDelts]),
        stage("pushup.oneArm", "Einarmige Liegestütze", .reps(3), primary: [.chest], secondary: [.triceps, .abs]),
    ])

    private static let dips = Skill(id: "dips", name: "Dips", category: .push, stages: [
        stage("dips.full", "Dips", .reps(10), kind: .weightedBodyweight, primary: [.chest, .triceps], secondary: [.frontDelts]),
        stage("dips.rings", "Ring-Dips", .reps(8), primary: [.chest, .triceps], secondary: [.frontDelts]),
    ])

    private static let planche = Skill(id: "planche", name: "Planche", category: .push, stages: [
        stage("planche.lean", "Planche Lean", .hold(30), kind: .duration, primary: [.frontDelts], secondary: [.chest, .abs]),
        stage("planche.tuck", "Tuck Planche", .hold(15), kind: .duration, primary: [.frontDelts], secondary: [.chest, .triceps, .abs]),
        stage("planche.advTuck", "Advanced Tuck Planche", .hold(12), kind: .duration, primary: [.frontDelts], secondary: [.chest, .triceps, .abs]),
        stage("planche.straddle", "Straddle Planche", .hold(8), kind: .duration, primary: [.frontDelts], secondary: [.chest, .triceps, .abs]),
        stage("planche.full", "Planche", .hold(5), kind: .duration, primary: [.frontDelts], secondary: [.chest, .triceps, .abs]),
    ])

    private static let handstand = Skill(id: "handstand", name: "Handstand", category: .push, stages: [
        stage("handstand.wall", "Wand-Handstand", .hold(45), kind: .duration, primary: [.frontDelts], secondary: [.triceps, .abs]),
        stage("handstand.free", "Freier Handstand", .hold(20), kind: .duration, primary: [.frontDelts], secondary: [.triceps, .abs]),
        stage("handstand.wallPushup", "Handstand-Liegestütze an der Wand", .reps(5), primary: [.frontDelts, .triceps], secondary: [.upperBack]),
        stage("handstand.freePushup", "Freie Handstand-Liegestütze", .reps(3), primary: [.frontDelts, .triceps], secondary: [.upperBack, .abs]),
    ])

    // MARK: Rumpf

    private static let lSit = Skill(id: "lsit", name: "L-Sit", category: .core, stages: [
        stage("lsit.tuck", "Tuck L-Sit", .hold(20), kind: .duration, primary: [.abs], secondary: [.triceps]),
        stage("lsit.full", "L-Sit", .hold(15), kind: .duration, primary: [.abs], secondary: [.triceps, .quads]),
        stage("lsit.vsit", "V-Sit", .hold(5), kind: .duration, primary: [.abs], secondary: [.triceps, .frontDelts]),
    ])

    private static let dragonFlag = Skill(id: "dragonflag", name: "Dragon Flag", category: .core, stages: [
        stage("dragonflag.legRaise", "Beinheben hängend", .reps(12), primary: [.abs]),
        stage("dragonflag.toesToBar", "Toes to Bar", .reps(10), primary: [.abs], secondary: [.lats]),
        stage("dragonflag.full", "Dragon Flag", .reps(5), primary: [.abs], secondary: [.lowerBack]),
    ])

    // MARK: Beine

    private static let pistol = Skill(id: "pistol", name: "Pistol Squat", category: .legs, stages: [
        stage("pistol.box", "Box-Pistol-Squats", .reps(8), unilateral: true, primary: [.quads, .glutes]),
        stage("pistol.full", "Pistol Squats", .reps(5), unilateral: true, primary: [.quads, .glutes], secondary: [.abs]),
        stage("pistol.shrimp", "Shrimp Squats", .reps(5), unilateral: true, primary: [.quads, .glutes], secondary: [.hamstrings]),
    ])

    private static let nordic = Skill(id: "nordic", name: "Nordic Curl", category: .legs, stages: [
        stage("nordic.negative", "Negative Nordic Curls", .reps(5), primary: [.hamstrings], secondary: [.glutes]),
        stage("nordic.full", "Nordic Curls", .reps(3), primary: [.hamstrings], secondary: [.glutes, .calves]),
    ])

    private static func stage(
        _ id: String,
        _ name: String,
        _ goal: SkillGoal,
        kind: ExerciseKind = .bodyweight,
        unilateral: Bool = false,
        primary: Set<MuscleGroup>,
        secondary: Set<MuscleGroup> = []
    ) -> SkillStage {
        SkillStage(
            id: id,
            goal: goal,
            exercise: ExerciseDraft(
                name: name,
                kind: kind,
                equipment: .bodyweight,
                isUnilateral: unilateral,
                primaryMuscles: primary,
                secondaryMuscles: secondary,
                restSeconds: kind == .duration ? 120 : 150
            )
        )
    }
}
