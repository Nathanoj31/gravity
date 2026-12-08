import Analytics
import Foundation
import Persistence

/// Max-Test für die App (CA-09): welche Übungen getestet werden und wann der nächste Test fällig ist.
/// Hält die Analytics-Typen aus dem App-Target heraus.
@MainActor
public enum MaxTestSupport {
    /// Übungen des Max-Tests: Grundübungen und die aktuelle Stufe jedes begonnenen Halte-Skills.
    public static func exercises(from exercises: [Exercise]) -> [Exercise] {
        let report = SkillReport(exercises: exercises)
        return report.maxTestStageIDs.compactMap { stage in
            exercises.first { $0.id == report.exerciseIDs[stage] }
        }
    }

    /// Nächster fälliger Test nach der Einstellung; `nil` ohne bisherigen Test oder wenn aus.
    public static func nextDue(exercises: [Exercise]) -> Date? {
        MaxTestReport(exercises: exercises).nextDue(intervalWeeks: MaxTestReminder.intervalWeeks)
    }
}
