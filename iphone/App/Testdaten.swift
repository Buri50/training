#if DEBUG
import HealthKit

/// Nur für den Test im Simulator: legt ein Training mit Puls, Schritte und Schlaf in Apple Health an.
enum Testdaten {
    static var gewollt: Bool { ProcessInfo.processInfo.arguments.contains("-testdaten") }

    static func anlegen(_ speicher: HKHealthStore) async throws {
        let schritte = HKQuantityType(.stepCount), puls = HKQuantityType(.heartRate), energie = HKQuantityType(.activeEnergyBurned), schlaf = HKCategoryType(.sleepAnalysis)
        try await speicher.requestAuthorization(toShare: [schritte, puls, energie, schlaf, HKObjectType.workoutType()], read: [])
        let ende = Date().addingTimeInterval(-600), start = ende.addingTimeInterval(-3000), schlag = HKUnit(from: "count/min")
        var werte: [HKSample] = [HKQuantitySample(type: schritte, quantity: HKQuantity(unit: .count(), doubleValue: 4321), start: start, end: start.addingTimeInterval(300)),
                                 HKCategorySample(type: schlaf, value: HKCategoryValueSleepAnalysis.asleepCore.rawValue, start: start.addingTimeInterval(-10 * 3600), end: start.addingTimeInterval(-3 * 3600))]
        for i in 0..<20 { werte.append(HKQuantitySample(type: puls, quantity: HKQuantity(unit: schlag, doubleValue: 100 + Double(i)), start: start.addingTimeInterval(Double(i) * 120), end: start.addingTimeInterval(Double(i) * 120))) }
        try await speicher.save(werte)
        let einstellung = HKWorkoutConfiguration()
        einstellung.activityType = .traditionalStrengthTraining
        let bauer = HKWorkoutBuilder(healthStore: speicher, configuration: einstellung, device: nil)
        try await bauer.beginCollection(at: start)
        try await bauer.addSamples([HKQuantitySample(type: energie, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: 345), start: start, end: ende)])
        try await bauer.endCollection(at: ende)
        _ = try await bauer.finishWorkout()
    }
}
#endif
