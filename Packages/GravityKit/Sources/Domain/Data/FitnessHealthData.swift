import Foundation

/// Ein Messwert aus Apple Health zu einem Zeitpunkt, z. B. ein Pulsschlag oder ein VO₂max-Wert.
public struct HealthReading: Hashable, Sendable {
    public var date: Date
    public var value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

/// Geschlecht aus Apple Health; nur für die Einstufung von VO₂max und Ruhepuls.
public enum HealthSex: String, Hashable, Sendable {
    case female
    case male
    case other
}

/// Angaben aus dem Health-Profil, die Einstufungen und Pulszonen brauchen.
public struct FitnessProfile: Hashable, Sendable {
    public var birthDate: Date?
    public var sex: HealthSex?

    public init(birthDate: Date? = nil, sex: HealthSex? = nil) {
        self.birthDate = birthDate
        self.sex = sex
    }

    /// Alter in ganzen Jahren; `nil` ohne Geburtsdatum.
    public func age(at date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Int? {
        guard let birthDate else { return nil }
        return calendar.dateComponents([.year], from: birthDate, to: date).year
    }
}

/// Werte aus Apple Health für die Kacheln „Herz & Fitness“ sowie „Ernährung & Schlaf“.
///
/// Gravity speichert diese Werte nicht, sondern liest sie bei jeder Anzeige frisch aus Health.
public struct FitnessHealthData: Hashable, Sendable {
    /// VO₂max in ml/(kg·min), ein Wert je Tag, älteste zuerst.
    public var vo2Max: [HealthReading]
    /// Ruhepuls in Schlägen pro Minute, ein Wert je Tag, älteste zuerst.
    public var restingHeartRate: [HealthReading]
    /// Herzfrequenzvariabilität (SDNN) in Millisekunden, Schnitt je Tag, älteste zuerst.
    public var heartRateVariability: [HealthReading]
    /// Aktive Energie in kcal je Training (Gravity-ID).
    public var workoutEnergy: [UUID: Double]
    /// Pulswerte je Training (Gravity-ID), älteste zuerst.
    public var workoutHeartRates: [UUID: [HealthReading]]
    public var profile: FitnessProfile
    /// Protein in Gramm, Summe je Tag, älteste zuerst; Tage ohne Eintrag fehlen.
    public var protein: [HealthReading]
    /// Aufgenommene Energie in kcal, Summe je Tag, älteste zuerst; Tage ohne Eintrag fehlen.
    public var dietaryEnergy: [HealthReading]
    /// Schlaf je Nacht, älteste zuerst.
    public var sleep: [SleepNight]

    public init(
        vo2Max: [HealthReading] = [],
        restingHeartRate: [HealthReading] = [],
        heartRateVariability: [HealthReading] = [],
        workoutEnergy: [UUID: Double] = [:],
        workoutHeartRates: [UUID: [HealthReading]] = [:],
        profile: FitnessProfile = FitnessProfile(),
        protein: [HealthReading] = [],
        dietaryEnergy: [HealthReading] = [],
        sleep: [SleepNight] = []
    ) {
        self.vo2Max = vo2Max
        self.restingHeartRate = restingHeartRate
        self.heartRateVariability = heartRateVariability
        self.workoutEnergy = workoutEnergy
        self.workoutHeartRates = workoutHeartRates
        self.profile = profile
        self.protein = protein
        self.dietaryEnergy = dietaryEnergy
        self.sleep = sleep
    }
}
