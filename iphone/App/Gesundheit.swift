import CoreLocation
import HealthKit

/// Liest Watch-Daten aus Apple Health. Die App schreibt nichts hinein und schickt nichts weg.
final class Gesundheit: @unchecked Sendable {
    static let shared = Gesundheit()
    private let speicher = HKHealthStore()

    struct Messwert: Sendable {
        let typ: String      // Name des Typs bei Apple, ohne „HKQuantityTypeIdentifier“
        let name: String     // Name, den die Oberfläche kennt
        let einheit: String  // Schreibweise von HKUnit
        let anzeige: String  // Einheit für die Oberfläche
    }

    static let messwerte: [Messwert] = [
        .init(typ: "ActiveEnergyBurned", name: "active_energy", einheit: "kcal", anzeige: "kcal"),
        .init(typ: "BasalEnergyBurned", name: "basal_energy_burned", einheit: "kcal", anzeige: "kcal"),
        .init(typ: "StepCount", name: "step_count", einheit: "count", anzeige: "count"),
        .init(typ: "DistanceWalkingRunning", name: "walking_running_distance", einheit: "km", anzeige: "km"),
        .init(typ: "AppleExerciseTime", name: "apple_exercise_time", einheit: "min", anzeige: "min"),
        .init(typ: "AppleStandTime", name: "apple_stand_time", einheit: "min", anzeige: "min"),
        .init(typ: "FlightsClimbed", name: "flights_climbed", einheit: "count", anzeige: "count"),
        .init(typ: "DistanceCycling", name: "cycling_distance", einheit: "km", anzeige: "km"),
        .init(typ: "DistanceSwimming", name: "swimming_distance", einheit: "m", anzeige: "m"),
        .init(typ: "DistanceDownhillSnowSports", name: "downhill_snow_sports_distance", einheit: "km", anzeige: "km"),
        .init(typ: "DistanceRowing", name: "rowing_distance", einheit: "km", anzeige: "km"),
        .init(typ: "TimeInDaylight", name: "time_in_daylight", einheit: "min", anzeige: "min"),
        .init(typ: "RunningSpeed", name: "running_speed", einheit: "km/hr", anzeige: "km/h"),
        .init(typ: "RunningPower", name: "running_power", einheit: "W", anzeige: "W"),
        .init(typ: "CyclingSpeed", name: "cycling_speed", einheit: "km/hr", anzeige: "km/h"),
        .init(typ: "HeartRate", name: "heart_rate", einheit: "count/min", anzeige: "count/min"),
        .init(typ: "RestingHeartRate", name: "resting_heart_rate", einheit: "count/min", anzeige: "count/min"),
        .init(typ: "WalkingHeartRateAverage", name: "walking_heart_rate_average", einheit: "count/min", anzeige: "count/min"),
        .init(typ: "HeartRateVariabilitySDNN", name: "heart_rate_variability", einheit: "ms", anzeige: "ms"),
        .init(typ: "HeartRateRecoveryOneMinute", name: "cardio_recovery", einheit: "count/min", anzeige: "count/min"),
        .init(typ: "VO2Max", name: "vo2_max", einheit: "ml/(kg*min)", anzeige: "ml/(kg·min)"),
        .init(typ: "AtrialFibrillationBurden", name: "atrial_fibrillation_burden", einheit: "%", anzeige: "%"),
        .init(typ: "OxygenSaturation", name: "blood_oxygen_saturation", einheit: "%", anzeige: "%"),
        .init(typ: "RespiratoryRate", name: "respiratory_rate", einheit: "count/min", anzeige: "count/min"),
        .init(typ: "AppleSleepingBreathingDisturbances", name: "breathing_disturbances", einheit: "count", anzeige: "count"),
        .init(typ: "WalkingSpeed", name: "walking_speed", einheit: "km/hr", anzeige: "km/h"),
        .init(typ: "WalkingStepLength", name: "walking_step_length", einheit: "cm", anzeige: "cm"),
        .init(typ: "WalkingAsymmetryPercentage", name: "walking_asymmetry_percentage", einheit: "%", anzeige: "%"),
        .init(typ: "WalkingDoubleSupportPercentage", name: "walking_double_support_percentage", einheit: "%", anzeige: "%"),
        .init(typ: "AppleWalkingSteadiness", name: "walking_steadiness", einheit: "%", anzeige: "%"),
        .init(typ: "SixMinuteWalkTestDistance", name: "six_minute_walking_test_distance", einheit: "m", anzeige: "m"),
        .init(typ: "StairAscentSpeed", name: "stair_speed_up", einheit: "m/s", anzeige: "m/s"),
        .init(typ: "StairDescentSpeed", name: "stair_speed_down", einheit: "m/s", anzeige: "m/s"),
        .init(typ: "AppleSleepingWristTemperature", name: "apple_sleeping_wrist_temperature", einheit: "degC", anzeige: "degC"),
        .init(typ: "HeadphoneAudioExposure", name: "headphone_audio_exposure", einheit: "dBASPL", anzeige: "dBASPL"),
        .init(typ: "EnvironmentalAudioExposure", name: "environmental_audio_exposure", einheit: "dBASPL", anzeige: "dBASPL"),
        .init(typ: "BodyMass", name: "body_mass", einheit: "kg", anzeige: "kg"),
        .init(typ: "Height", name: "height", einheit: "cm", anzeige: "cm"),
        .init(typ: "BodyMassIndex", name: "body_mass_index", einheit: "count", anzeige: "count"),
        .init(typ: "BodyFatPercentage", name: "body_fat_percentage", einheit: "%", anzeige: "%"),
        .init(typ: "LeanBodyMass", name: "lean_body_mass", einheit: "kg", anzeige: "kg"),
        .init(typ: "BodyTemperature", name: "body_temperature", einheit: "degC", anzeige: "degC")
    ]

    private static let blutdruck = [("systolic", "BloodPressureSystolic"), ("diastolic", "BloodPressureDiastolic")]

    /// Typen, die es auf diesem iOS nicht gibt, fallen einfach weg.
    private static func mengentyp(_ name: String) -> HKQuantityType? {
        HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: "HKQuantityTypeIdentifier" + name))
    }

    private static let schlaf = HKCategoryType(.sleepAnalysis)
    private static let stehen = HKCategoryType(.appleStandHour)
    private static let achtsam = HKCategoryType(.mindfulSession)

    private var lesetypen: Set<HKObjectType> {
        var typen: Set<HKObjectType> = [Self.schlaf, Self.stehen, Self.achtsam, HKObjectType.workoutType(), HKSeriesType.workoutRoute(), HKObjectType.activitySummaryType()]
        for name in Self.messwerte.map(\.typ) + Self.blutdruck.map(\.1) {
            if let typ = Self.mengentyp(name) { typen.insert(typ) }
        }
        return typen
    }

    /// Fragt nach der Erlaubnis. Was jemand ablehnt, verrät Apple nicht: Diese Werte fehlen dann einfach.
    func erlauben() async throws -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        #if DEBUG
        if Testdaten.gewollt { try await Self.zweimal { try await Testdaten.anlegen(self.speicher) } }
        #endif
        try await Self.zweimal { try await self.speicher.requestAuthorization(toShare: [], read: self.lesetypen) }
        return true
    }

    /// Kurz nach dem Einschalten ist Apple Health manchmal noch nicht bereit. Dann hilft ein zweiter Versuch.
    private static func zweimal(_ schritt: () async throws -> Void) async throws {
        do { try await schritt() } catch {
            NSLog("Apple Health, erster Versuch: %@", "\(error)")
            try await Task.sleep(nanoseconds: 2_000_000_000)
            try await schritt()
        }
    }

    // MARK: - Lesen

    func lesen(ab: Date) async throws -> String {
        guard HKHealthStore.isHealthDataAvailable() else { return "{}" }
        let kalender = Calendar.current, jetzt = Date()
        let frueh = kalender.date(byAdding: .day, value: -400, to: jetzt)!
        let von = kalender.startOfDay(for: max(min(ab, jetzt), frueh))
        // Stundenwerte braucht die App nur für die letzten 14 Tage, davor reicht ein Wert pro Tag.
        let grenze = max(von, kalender.date(byAdding: .day, value: -14, to: kalender.startOfDay(for: jetzt))!)

        var metriken: [[String: Any]] = [], neueste: [String: Any] = [:]
        for wert in Self.messwerte {
            guard let typ = Self.mengentyp(wert.typ) else { continue }
            let einheit = HKUnit(from: wert.einheit)
            guard typ.is(compatibleWith: einheit) else { continue }
            var daten: [[String: Any]] = []
            if von < grenze { daten += await statistik(typ, einheit, von: von, bis: grenze, stundenweise: false).daten }
            let frisch = await statistik(typ, einheit, von: grenze, bis: jetzt, stundenweise: true)
            daten += frisch.daten
            if !daten.isEmpty { metriken.append(["name": wert.name, "units": wert.anzeige, "data": daten]) }
            if let n = frisch.neuester { neueste[wert.name] = ["date": Self.text(n.0), "qty": n.1, "units": wert.anzeige] }
        }
        let druck = await blutdruckLesen(von: von, bis: jetzt)
        if !druck.isEmpty { metriken.append(["name": "blood_pressure", "units": "mmHg", "data": druck]) }
        let nacht = await schlafLesen(von: kalender.date(byAdding: .day, value: -1, to: von)!, bis: jetzt)
        if !nacht.isEmpty { metriken.append(["name": "sleep_analysis", "units": "hr", "data": nacht]) }
        let steh = await kategorie(Self.stehen, von: von, bis: jetzt).filter { $0.value == HKCategoryValueAppleStandHour.stood.rawValue }
        if !steh.isEmpty { metriken.append(["name": "apple_stand_hour", "units": "count", "data": steh.map { ["date": Self.text($0.startDate), "qty": 1] as [String: Any] }]) }
        let ruhe = await kategorie(Self.achtsam, von: von, bis: jetzt)
        if !ruhe.isEmpty { metriken.append(["name": "mindful_minutes", "units": "min", "data": ruhe.map { ["date": Self.text($0.startDate), "qty": $0.endDate.timeIntervalSince($0.startDate) / 60, "source": $0.sourceRevision.source.name] as [String: Any] }]) }

        var antwort: [String: Any] = ["metrics": metriken, "neueste": neueste, "workouts": await trainings(von: von, bis: jetzt)]
        if let ziele = await ringziele() { antwort["ziele"] = ziele }
        let daten = try JSONSerialization.data(withJSONObject: antwort)
        return String(decoding: daten, as: UTF8.self)
    }

    /// Fasst Werte je Stunde oder Tag zusammen. Apple zählt iPhone und Watch dabei nicht doppelt.
    private func statistik(_ typ: HKQuantityType, _ einheit: HKUnit, von: Date, bis: Date, stundenweise: Bool) async -> (daten: [[String: Any]], neuester: (Date, Double)?) {
        let summe = typ.aggregationStyle == .cumulative
        let optionen: HKStatisticsOptions = summe ? .cumulativeSum : [.discreteAverage, .discreteMin, .discreteMax, .mostRecent]
        let schritt = stundenweise ? DateComponents(hour: 1) : DateComponents(day: 1)
        return await withCheckedContinuation { weiter in
            let abfrage = HKStatisticsCollectionQuery(quantityType: typ, quantitySamplePredicate: HKQuery.predicateForSamples(withStart: von, end: bis, options: .strictStartDate), options: optionen, anchorDate: Calendar.current.startOfDay(for: von), intervalComponents: schritt)
            abfrage.initialResultsHandler = { _, ergebnis, _ in
                var daten: [[String: Any]] = [], neuester: (Date, Double)?
                for s in ergebnis?.statistics() ?? [] {
                    // Bei Tageswerten zählt die Mittagszeit, dann verschiebt die Zeitumstellung nichts.
                    let zeit = Self.text(stundenweise ? s.startDate : s.startDate.addingTimeInterval(12 * 3600))
                    if summe {
                        guard let v = Self.zahl(s.sumQuantity(), einheit), v > 0 else { continue }
                        daten.append(["date": zeit, "qty": v])
                    } else {
                        guard let v = Self.zahl(s.averageQuantity(), einheit) else { continue }
                        daten.append(["date": zeit, "Avg": v, "Min": Self.zahl(s.minimumQuantity(), einheit) ?? v, "Max": Self.zahl(s.maximumQuantity(), einheit) ?? v])
                        if let n = Self.zahl(s.mostRecentQuantity(), einheit), let wann = s.mostRecentQuantityDateInterval()?.start { neuester = (wann, n) }
                    }
                }
                weiter.resume(returning: (daten, neuester))
            }
            speicher.execute(abfrage)
        }
    }

    private func blutdruckLesen(von: Date, bis: Date) async -> [[String: Any]] {
        var nachZeit: [String: [String: Any]] = [:]
        for (feld, name) in Self.blutdruck {
            guard let typ = Self.mengentyp(name) else { continue }
            for d in await statistik(typ, .millimeterOfMercury(), von: von, bis: bis, stundenweise: false).daten {
                guard let zeit = d["date"] as? String, let v = d["Avg"] as? Double else { continue }
                nachZeit[zeit, default: ["date": zeit]][feld] = v
            }
        }
        return nachZeit.keys.sorted().compactMap { nachZeit[$0] }
    }

    private func kategorie(_ typ: HKCategoryType, von: Date, bis: Date) async -> [HKCategorySample] {
        await proben(typ, HKQuery.predicateForSamples(withStart: von, end: bis)).compactMap { $0 as? HKCategorySample }
    }

    private func schlafLesen(von: Date, bis: Date) async -> [[String: Any]] {
        let schlafend = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        return await kategorie(Self.schlaf, von: von, bis: bis).compactMap { probe in
            let art: String
            if schlafend.contains(probe.value) { art = "Asleep" } else if probe.value == HKCategoryValueSleepAnalysis.inBed.rawValue { art = "InBed" } else { return nil }
            return ["startDate": Self.text(probe.startDate), "endDate": Self.text(probe.endDate), "value": art, "qty": probe.endDate.timeIntervalSince(probe.startDate) / 3600, "source": probe.sourceRevision.source.name]
        }
    }

    private func trainings(von: Date, bis: Date) async -> [[String: Any]] {
        let liste = await proben(HKObjectType.workoutType(), HKQuery.predicateForSamples(withStart: von, end: bis)).compactMap { $0 as? HKWorkout }
        let puls = HKQuantityType(.heartRate), schlag = HKUnit(from: "count/min")
        let mitStrecke = Set(liste.suffix(40).map(\.uuid))
        var ergebnis: [[String: Any]] = []
        for t in liste {
            var x: [String: Any] = ["name": Self.sportart(t.workoutActivityType), "start": Self.text(t.startDate), "end": Self.text(t.endDate), "duration": t.duration]
            if let v = Self.zahl(t.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity(), .kilocalorie()) { x["activeEnergyBurned"] = ["qty": v, "units": "kcal"] }
            for name in ["DistanceWalkingRunning", "DistanceCycling", "DistanceSwimming", "DistanceRowing", "DistanceDownhillSnowSports"] {
                if let typ = Self.mengentyp(name), let v = Self.zahl(t.statistics(for: typ)?.sumQuantity(), .meterUnit(with: .kilo)), v > 0 {
                    x["distance"] = ["qty": v, "units": "km"]
                    break
                }
            }
            if let s = t.statistics(for: puls) {
                if let v = Self.zahl(s.averageQuantity(), schlag) { x["avgHeartRate"] = v }
                if let v = Self.zahl(s.maximumQuantity(), schlag) { x["maxHeartRate"] = v }
            }
            if x["distance"] != nil, mitStrecke.contains(t.uuid) {
                let weg = await strecke(t)
                if weg.count >= 5 { x["route"] = weg }
            }
            ergebnis.append(x)
        }
        return ergebnis
    }

    private func strecke(_ training: HKWorkout) async -> [[String: Any]] {
        var punkte: [CLLocation] = []
        for case let weg as HKWorkoutRoute in await proben(HKSeriesType.workoutRoute(), HKQuery.predicateForObjects(from: training)) {
            punkte += await orte(weg)
        }
        let abstand = max(1, punkte.count / 400)
        return punkte.enumerated().filter { $0.offset % abstand == 0 }.map { _, p in
            ["latitude": p.coordinate.latitude, "longitude": p.coordinate.longitude, "altitude": p.altitude, "horizontalAccuracy": p.horizontalAccuracy]
        }
    }

    private func orte(_ weg: HKWorkoutRoute) async -> [CLLocation] {
        await withCheckedContinuation { weiter in
            let sammler = Sammler()
            speicher.execute(HKWorkoutRouteQuery(route: weg) { _, neu, fertig, fehler in
                guard !sammler.gemeldet else { return }
                sammler.punkte += neu ?? []
                if fertig || fehler != nil { sammler.gemeldet = true; weiter.resume(returning: sammler.punkte) }
            })
        }
    }

    /// HealthKit liefert lange Strecken in mehreren Teilen, immer nacheinander.
    private final class Sammler: @unchecked Sendable {
        var punkte: [CLLocation] = []
        var gemeldet = false
    }

    private func ringziele() async -> [String: Any]? {
        let kalender = Calendar.current
        var tag = kalender.dateComponents([.era, .year, .month, .day], from: Date())
        tag.calendar = kalender
        let praedikat = HKQuery.predicateForActivitySummary(with: tag)
        return await withCheckedContinuation { weiter in
            speicher.execute(HKActivitySummaryQuery(predicate: praedikat) { _, liste, _ in
                guard let s = liste?.last, let energie = Self.zahl(s.activeEnergyBurnedGoal, .kilocalorie()), energie > 0 else {
                    weiter.resume(returning: nil)
                    return
                }
                weiter.resume(returning: ["d": String(Self.text(Date()).prefix(10)), "energie": energie.rounded(), "minuten": Self.zahl(s.appleExerciseTimeGoal, .minute()) ?? 0, "stehen": Self.zahl(s.appleStandHoursGoal, .count()) ?? 0])
            })
        }
    }

    private func proben(_ typ: HKSampleType, _ praedikat: NSPredicate) async -> [HKSample] {
        await withCheckedContinuation { weiter in
            let ordnung = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            speicher.execute(HKSampleQuery(sampleType: typ, predicate: praedikat, limit: HKObjectQueryNoLimit, sortDescriptors: [ordnung]) { _, liste, _ in
                weiter.resume(returning: liste ?? [])
            })
        }
    }

    // MARK: - Helfer

    private static func zahl(_ menge: HKQuantity?, _ einheit: HKUnit) -> Double? {
        guard let menge, menge.is(compatibleWith: einheit) else { return nil }
        let v = menge.doubleValue(for: einheit)
        return v.isFinite ? v : nil
    }

    static func text(_ zeit: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return f.string(from: zeit)
    }

    static func sportart(_ art: HKWorkoutActivityType) -> String {
        switch art {
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "Strength Training"
        case .coreTraining: return "Core Training"
        case .highIntensityIntervalTraining: return "High Intensity Interval Training"
        case .jumpRope: return "Jump Rope"
        case .elliptical: return "Elliptical"
        case .rowing: return "Rowing"
        case .swimming: return "Swimming"
        case .cycling: return "Cycling"
        case .hiking: return "Hiking"
        case .running: return "Running"
        case .walking: return "Walking"
        case .yoga: return "Yoga"
        case .pilates: return "Pilates"
        case .cardioDance, .socialDance: return "Dance"
        default: return "Other"
        }
    }
}
