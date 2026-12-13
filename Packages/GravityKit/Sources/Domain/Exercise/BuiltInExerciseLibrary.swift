/// Große Übungsbibliothek (EX-02): Gym- und Calisthenics-Übungen über die Grundliste hinaus.
///
/// Griffvarianten (Untergriff, eng, neutral) sind keine eigenen Übungen, sie stehen am Satz (CA-10).
/// Technik-Hinweise je Übung: `ExerciseGuide`.
extension BuiltInExerciseCatalog {
    static let library: [ExerciseDraft] = chestLibrary + backLibrary + shoulderLibrary + armLibrary
        + legLibrary + coreLibrary + calisthenicsLibrary + cardioLibrary

    private static let chestLibrary: [ExerciseDraft] = [
        entry("Schrägbankdrücken Langhantel", .barbell, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 150),
        entry("Negativbankdrücken", .barbell, primary: [.chest], secondary: [.triceps], rest: 150),
        entry("Bankdrücken Kurzhantel", .dumbbell, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 150),
        entry("Enges Bankdrücken", .barbell, primary: [.triceps, .chest], secondary: [.frontDelts], rest: 150),
        entry("Schrägbankdrücken Multipresse", .machine, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 150),
        entry("Brustpresse Maschine", .machine, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 120),
        entry("Schräge Brustpresse Maschine", .machine, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 120),
        entry("Brustpresse plate-loaded", .plateLoaded, primary: [.chest], secondary: [.frontDelts, .triceps], rest: 120),
        entry("Flys Kurzhantel", .dumbbell, primary: [.chest], secondary: [.frontDelts], rest: 90),
        entry("Kabel-Crossover von unten", .cable, primary: [.chest], secondary: [.frontDelts], rest: 90),
        entry("Pullover Kurzhantel", .dumbbell, primary: [.lats, .chest], secondary: [.triceps], rest: 90),
        entry("Liegestütze mit erhöhten Füßen", .bodyweight, kind: .bodyweight, primary: [.chest, .frontDelts], secondary: [.triceps], rest: 90),
        entry("Ring-Liegestütze", .other, kind: .bodyweight, primary: [.chest], secondary: [.triceps, .frontDelts], rest: 90),
        entry("Pseudo-Planche-Liegestütze", .bodyweight, kind: .bodyweight, primary: [.chest, .frontDelts], secondary: [.triceps], rest: 120),
    ]

    private static let backLibrary: [ExerciseDraft] = [
        entry("Latzug-Maschine", .machine, primary: [.lats], secondary: [.biceps, .upperBack], rest: 120),
        entry("Straight-Arm Pulldown", .cable, primary: [.lats], secondary: [.triceps], rest: 90),
        entry("T-Bar-Rudern", .plateLoaded, primary: [.upperBack, .lats], secondary: [.biceps, .rearDelts], rest: 150),
        entry("Brustgestütztes Rudern Maschine", .machine, primary: [.upperBack, .lats], secondary: [.biceps, .rearDelts], rest: 120),
        entry("Brustgestütztes Kurzhantelrudern", .dumbbell, primary: [.upperBack], secondary: [.lats, .rearDelts, .biceps], rest: 120),
        entry("Pendlay-Rudern", .barbell, primary: [.upperBack, .lats], secondary: [.biceps, .rearDelts, .lowerBack], rest: 150),
        entry("Einarmiges Kabelrudern", .cable, unilateral: true, primary: [.lats], secondary: [.biceps, .upperBack], rest: 90),
        entry("Rudern an Ringen", .other, kind: .bodyweight, primary: [.upperBack, .lats], secondary: [.biceps, .rearDelts], rest: 90),
        entry("Shrugs Langhantel", .barbell, primary: [.upperBack], secondary: [.forearms], rest: 90),
        entry("Shrugs Kurzhantel", .dumbbell, primary: [.upperBack], secondary: [.forearms], rest: 90),
        entry("Rack Pulls", .barbell, primary: [.lowerBack, .upperBack, .glutes], secondary: [.hamstrings, .forearms], rest: 180),
        entry("Sumo-Kreuzheben", .barbell, primary: [.glutes, .hamstrings], secondary: [.quads, .adductors, .lowerBack], rest: 180),
        entry("Trap-Bar-Kreuzheben", .barbell, primary: [.quads, .glutes], secondary: [.hamstrings, .lowerBack, .upperBack], rest: 180),
        entry("Good Mornings", .barbell, primary: [.hamstrings, .lowerBack], secondary: [.glutes], rest: 120),
        entry("Hyperextensions 45°", .bodyweight, kind: .weightedBodyweight, primary: [.glutes, .lowerBack], secondary: [.hamstrings], rest: 90),
        entry("Superman", .bodyweight, kind: .bodyweight, primary: [.lowerBack], secondary: [.glutes], rest: 60),
        entry("Dead Hang", .bodyweight, kind: .duration, primary: [.forearms], secondary: [.lats], rest: 90),
        entry("Scapula-Pull-ups", .bodyweight, kind: .bodyweight, primary: [.upperBack], secondary: [.lats], rest: 90),
    ]

    private static let shoulderLibrary: [ExerciseDraft] = [
        entry("Schulterdrücken Langhantel stehend", .barbell, primary: [.frontDelts], secondary: [.sideDelts, .triceps, .abs], rest: 150),
        entry("Schulterdrücken Maschine", .machine, primary: [.frontDelts], secondary: [.sideDelts, .triceps], rest: 120),
        entry("Arnold Press", .dumbbell, primary: [.frontDelts, .sideDelts], secondary: [.triceps], rest: 120),
        entry("Landmine Press", .barbell, unilateral: true, primary: [.frontDelts], secondary: [.chest, .triceps], rest: 120),
        entry("Seitheben am Kabel", .cable, unilateral: true, primary: [.sideDelts], rest: 60),
        entry("Seitheben Maschine", .machine, primary: [.sideDelts], rest: 60),
        entry("Frontheben", .dumbbell, primary: [.frontDelts], secondary: [.sideDelts], rest: 60),
        entry("Vorgebeugtes Seitheben", .dumbbell, primary: [.rearDelts], secondary: [.upperBack], rest: 60),
        entry("Reverse Flys am Kabel", .cable, primary: [.rearDelts], secondary: [.upperBack], rest: 60),
        entry("Aufrechtes Rudern", .cable, primary: [.sideDelts], secondary: [.upperBack, .biceps], rest: 90),
        entry("Y-Heben", .dumbbell, primary: [.upperBack, .rearDelts], secondary: [.sideDelts], rest: 60),
        entry("Außenrotation am Kabel", .cable, unilateral: true, primary: [.rearDelts], secondary: [.upperBack], rest: 60),
        entry("Band Pull-aparts", .band, primary: [.rearDelts], secondary: [.upperBack], rest: 60),
        entry("Pike-Liegestütze", .bodyweight, kind: .bodyweight, primary: [.frontDelts], secondary: [.triceps, .sideDelts], rest: 90),
        entry("Pike-Liegestütze erhöht", .bodyweight, kind: .bodyweight, primary: [.frontDelts], secondary: [.triceps, .sideDelts], rest: 120),
    ]

    private static let armLibrary: [ExerciseDraft] = [
        entry("SZ-Curls", .barbell, primary: [.biceps], secondary: [.forearms], rest: 90),
        entry("Kabel-Curls", .cable, primary: [.biceps], secondary: [.forearms], rest: 60),
        entry("Schrägbank-Curls", .dumbbell, primary: [.biceps], rest: 90),
        entry("Konzentrations-Curls", .dumbbell, unilateral: true, primary: [.biceps], rest: 60),
        entry("Scott-Curls", .barbell, primary: [.biceps], secondary: [.forearms], rest: 90),
        entry("Bizeps-Maschine", .machine, primary: [.biceps], rest: 60),
        entry("Spider Curls", .dumbbell, primary: [.biceps], rest: 60),
        entry("Reverse Curls", .barbell, primary: [.forearms], secondary: [.biceps], rest: 60),
        entry("Handgelenk-Curls", .barbell, primary: [.forearms], rest: 60),
        entry("Farmer's Walk", .dumbbell, kind: .duration, primary: [.forearms, .upperBack], secondary: [.abs], rest: 90),
        entry("Trizepsdrücken mit Seil", .cable, primary: [.triceps], rest: 60),
        entry("Überkopf-Trizepsdrücken am Kabel", .cable, primary: [.triceps], rest: 60),
        entry("Überkopf-Trizepsdrücken Kurzhantel", .dumbbell, primary: [.triceps], rest: 90),
        entry("Kickbacks Kurzhantel", .dumbbell, unilateral: true, primary: [.triceps], rest: 60),
        entry("Skull Crusher Kurzhantel", .dumbbell, primary: [.triceps], rest: 90),
        entry("Dip-Maschine", .machine, primary: [.triceps], secondary: [.chest], rest: 90),
        entry("Bank-Dips", .bodyweight, kind: .bodyweight, primary: [.triceps], secondary: [.chest, .frontDelts], rest: 60),
        entry("Trizepsstrecken an der Stange", .bodyweight, kind: .bodyweight, primary: [.triceps], secondary: [.abs], rest: 90),
    ]

    private static let legLibrary: [ExerciseDraft] = [
        entry("Frontkniebeugen", .barbell, primary: [.quads], secondary: [.glutes, .abs, .upperBack], rest: 180),
        entry("Hackenschmidt-Kniebeugen", .plateLoaded, primary: [.quads], secondary: [.glutes], rest: 150),
        entry("Pendel-Kniebeugen", .plateLoaded, primary: [.quads], secondary: [.glutes], rest: 150),
        entry("Kniebeugen Multipresse", .machine, primary: [.quads, .glutes], secondary: [.adductors], rest: 150),
        entry("Goblet Squats", .dumbbell, primary: [.quads, .glutes], secondary: [.adductors, .abs], rest: 90),
        entry("Ausfallschritte Kurzhantel", .dumbbell, unilateral: true, primary: [.quads, .glutes], secondary: [.adductors, .hamstrings], rest: 120),
        entry("Gehende Ausfallschritte", .dumbbell, primary: [.quads, .glutes], secondary: [.hamstrings, .adductors], rest: 120),
        entry("Step-ups", .dumbbell, unilateral: true, primary: [.quads, .glutes], secondary: [.hamstrings], rest: 90),
        entry("Einbeinige Beinpresse", .plateLoaded, unilateral: true, primary: [.quads, .glutes], secondary: [.adductors], rest: 120),
        entry("Rumänisches Kreuzheben Kurzhantel", .dumbbell, primary: [.hamstrings, .glutes], secondary: [.lowerBack], rest: 120),
        entry("Einbeiniges Rumänisches Kreuzheben", .dumbbell, unilateral: true, primary: [.hamstrings, .glutes], secondary: [.lowerBack], rest: 90),
        entry("Beinbeuger sitzend", .machine, primary: [.hamstrings], rest: 90),
        entry("Hip Thrust Maschine", .machine, primary: [.glutes], secondary: [.hamstrings], rest: 120),
        entry("Glute Bridge", .bodyweight, kind: .bodyweight, primary: [.glutes], secondary: [.hamstrings], rest: 60),
        entry("Kabel-Kickbacks", .cable, unilateral: true, primary: [.glutes], secondary: [.hamstrings], rest: 60),
        entry("Kettlebell Swings", .kettlebell, primary: [.glutes, .hamstrings], secondary: [.lowerBack, .forearms], rest: 90),
        entry("Wadenheben sitzend", .machine, primary: [.calves], rest: 60),
        entry("Wadenheben an der Beinpresse", .plateLoaded, primary: [.calves], rest: 60),
        entry("Einbeiniges Wadenheben", .bodyweight, kind: .weightedBodyweight, unilateral: true, primary: [.calves], rest: 60),
        entry("Tibialis-Heben", .bodyweight, kind: .bodyweight, primary: [.calves], rest: 60),
        entry("Air Squats", .bodyweight, kind: .bodyweight, primary: [.quads, .glutes], rest: 60),
        entry("Jump Squats", .bodyweight, kind: .bodyweight, primary: [.quads, .glutes], secondary: [.calves], rest: 90),
        entry("Sissy Squats", .bodyweight, kind: .bodyweight, primary: [.quads], rest: 90),
        entry("Reverse Nordic Curls", .bodyweight, kind: .bodyweight, primary: [.quads], rest: 90),
        entry("Cossack Squats", .bodyweight, kind: .bodyweight, unilateral: true, primary: [.adductors, .quads], secondary: [.glutes], rest: 90),
        entry("Wandsitzen", .bodyweight, kind: .duration, primary: [.quads], secondary: [.glutes], rest: 60),
        entry("Copenhagen Plank", .bodyweight, kind: .duration, unilateral: true, primary: [.adductors], secondary: [.abs], rest: 60),
    ]

    private static let coreLibrary: [ExerciseDraft] = [
        entry("Crunches", .bodyweight, kind: .bodyweight, primary: [.abs], rest: 60),
        entry("Bauchmaschine", .machine, primary: [.abs], rest: 60),
        entry("Beinheben liegend", .bodyweight, kind: .bodyweight, primary: [.abs], rest: 60),
        entry("Knieheben hängend", .bodyweight, kind: .bodyweight, primary: [.abs], secondary: [.forearms], rest: 60),
        entry("Hollow Body Hold", .bodyweight, kind: .duration, primary: [.abs], rest: 60),
        entry("Hollow Body Rocks", .bodyweight, kind: .bodyweight, primary: [.abs], rest: 60),
        entry("Seitstütz", .bodyweight, kind: .duration, unilateral: true, primary: [.abs], secondary: [.abductors], rest: 60),
        entry("Ab-Roller", .other, kind: .bodyweight, primary: [.abs], secondary: [.lats], rest: 90),
        entry("Russian Twists", .dumbbell, primary: [.abs], rest: 60),
        entry("Pallof Press", .cable, unilateral: true, primary: [.abs], rest: 60),
        entry("Holzhacker am Kabel", .cable, unilateral: true, primary: [.abs], rest: 60),
        entry("Dead Bug", .bodyweight, kind: .bodyweight, primary: [.abs], rest: 60),
        entry("Bird Dog", .bodyweight, kind: .bodyweight, primary: [.lowerBack, .abs], secondary: [.glutes], rest: 60),
        entry("Mountain Climbers", .bodyweight, kind: .duration, primary: [.abs], secondary: [.quads, .frontDelts], rest: 60),
        entry("Scheibenwischer", .bodyweight, kind: .bodyweight, primary: [.abs], secondary: [.forearms], rest: 90),
        entry("Arch Hold", .bodyweight, kind: .duration, primary: [.lowerBack, .glutes], secondary: [.upperBack], rest: 60),
    ]

    private static let calisthenicsLibrary: [ExerciseDraft] = [
        entry("Typewriter-Klimmzüge", .bodyweight, kind: .bodyweight, primary: [.lats], secondary: [.biceps, .upperBack], rest: 150),
        entry("L-Sit-Klimmzüge", .bodyweight, kind: .bodyweight, primary: [.lats, .abs], secondary: [.biceps], rest: 150),
        entry("Front Lever Raises", .bodyweight, kind: .bodyweight, primary: [.lats, .abs], secondary: [.upperBack], rest: 120),
        entry("Ring-Muscle-up", .other, kind: .bodyweight, primary: [.lats, .triceps], secondary: [.chest, .biceps], rest: 180),
        entry("Stützhalten am Barren", .bodyweight, kind: .duration, primary: [.triceps], secondary: [.chest, .frontDelts], rest: 90),
        entry("Stützhalten an Ringen", .other, kind: .duration, primary: [.triceps, .chest], secondary: [.frontDelts], rest: 90),
        entry("Korean Dips", .bodyweight, kind: .bodyweight, primary: [.triceps, .frontDelts], secondary: [.chest], rest: 120),
        entry("Klatsch-Liegestütze", .bodyweight, kind: .bodyweight, primary: [.chest], secondary: [.triceps, .frontDelts], rest: 120),
        entry("Krähe", .bodyweight, kind: .duration, primary: [.frontDelts], secondary: [.abs, .triceps], rest: 60),
        entry("Handstand Wall Walks", .bodyweight, kind: .bodyweight, primary: [.frontDelts], secondary: [.triceps, .abs], rest: 120),
        entry("Skin the Cat", .other, kind: .bodyweight, primary: [.lats, .frontDelts], secondary: [.abs], rest: 120),
        entry("German Hang", .other, kind: .duration, primary: [.frontDelts, .chest], secondary: [.biceps], rest: 90),
        entry("Brücke", .bodyweight, kind: .duration, primary: [.lowerBack], secondary: [.glutes, .frontDelts], rest: 60),
        entry("Jefferson Curl", .dumbbell, primary: [.hamstrings, .lowerBack], rest: 90),
        entry("Burpees", .bodyweight, kind: .bodyweight, primary: [.quads, .chest], secondary: [.frontDelts, .abs], rest: 60),
    ]

    private static let cardioLibrary: [ExerciseDraft] = [
        entry("Seilspringen", .other, kind: .cardio, primary: [.calves]),
        entry("Air Bike", .cardioMachine, kind: .cardio),
        entry("SkiErg", .cardioMachine, kind: .cardio, primary: [.lats], secondary: [.triceps]),
        entry("Schlitten schieben", .other, kind: .cardio, primary: [.quads, .glutes], secondary: [.calves]),
        entry("Battle Ropes", .other, kind: .cardio, primary: [.frontDelts], secondary: [.abs]),
        entry("Treppenlaufen", .cardioMachine, kind: .cardio, primary: [.glutes, .quads]),
    ]
}
