import Foundation
import HealthKit

// Schlafdaten beobachten für Erinnerungen „nach dem Aufwachen“ (Variante 6A, 17.12.2026).
public extension HealthKitStore {
    func observeSleep(_ onChange: @escaping @Sendable () async -> Void) {
        let type = HKCategoryType(.sleepAnalysis)
        let query = HKObserverQuery(sampleType: type, predicate: nil) { _, completion, error in
            let done = ObserverCompletion(call: completion)
            guard error == nil else {
                done.call()
                return
            }
            Task {
                await onChange()
                done.call()
            }
        }
        store.execute(query)
        // Weckt die App, sobald die Uhr die Nacht ans iPhone gibt (Entitlement „Background Delivery“).
        store.enableBackgroundDelivery(for: type, frequency: .immediate) { _, _ in }
    }
}

/// Der Abschluss-Handler einer Observer-Query ist laut Apple aus jedem Thread aufrufbar.
private struct ObserverCompletion: @unchecked Sendable {
    let call: () -> Void
}
