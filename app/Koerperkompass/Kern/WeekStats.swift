import Foundation

// Reine Rechenlogik des Wochenberichts – ohne SwiftData, SwiftUI und ohne Texte. Die App füllt die Tageswerte aus
// ihren Einträgen (Core/WeekReport.swift) und macht aus der Empfehlung einen Satz.

/// Tageswerte: Tag („JJJJ-MM-TT“) → Wert. Fehlt ein Tag, gibt es dafür keine Daten (nicht: null).
struct DaySeries {
    var kcal: [String: Double] = [:]     // Essen und Getränke, nur Tage mit erfasstem Essen
    var protein: [String: Double] = [:]
    var water: [String: Double] = [:]    // Flüssigkeit in ml, nur Tage mit eingetragenen Getränken
    var sleep: [String: Double] = [:]    // Stunden
    var steps: [String: Double] = [:]
    var weight: [String: Double] = [:]   // letzte Messung des Tages in kg
    var training: Set<String> = []       // Tage mit Training
    var active: Set<String> = []         // Tage mit mindestens einer geschafften Quest
}

/// Kennzahlen einer Woche (die übergebenen Tage, ältester zuerst)
struct WeekStats: Equatable {
    var tracked = 0            // Tage mit erfasstem Essen
    var kcal: Double?          // Durchschnitte über die Tage mit Daten
    var protein: Double?
    var water: Double?
    var sleep: Double?
    var steps: Double?
    var trainings = 0          // Tage mit Training
    var activeDays = 0
    var weight: Double?        // letzte Messung in der Woche
    var weightChange: Double?  // gegenüber der letzten Messung davor, sonst gegenüber der ersten der Woche

    init(_ s: DaySeries, days: [String]) {
        func average(_ values: [String: Double]) -> Double? {
            let v = days.compactMap { values[$0] }
            return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
        }
        tracked = days.filter { s.kcal[$0] != nil }.count
        kcal = average(s.kcal)
        protein = average(s.protein)
        water = average(s.water)
        sleep = average(s.sleep)
        steps = average(s.steps)
        trainings = days.filter { s.training.contains($0) }.count
        activeDays = days.filter { s.active.contains($0) }.count
        let measured = days.filter { s.weight[$0] != nil }
        guard let last = measured.last, let first = days.first else { return }
        weight = s.weight[last]
        let before = s.weight.filter { $0.key < first }.max { $0.key < $1.key }?.value
        if let base = before ?? (measured.count > 1 ? s.weight[measured[0]] : nil), let weight {
            weightChange = weight - base
        }
    }
}

/// Ziele, gegen die der Wochenbericht vergleicht. 0 = wird nicht verfolgt (Modul ausgeschaltet).
struct WeekGoals: Equatable {
    enum Direction { case lose, maintain, gain }
    var direction = Direction.maintain
    var kcal = 0.0
    var protein = 0.0
    var water = 0.0
    var planned = 0            // geplante Trainingseinheiten der Woche laut Programm (0 = kein Programm)
    var tracksTraining = true  // Training wird überhaupt erfasst
}

/// Empfehlung der Woche nach festen Regeln – ohne KI, damit der Bericht immer und ohne Server funktioniert.
/// Es gewinnt die erste zutreffende Regel; die Reihenfolge geht von „Grundlage fehlt“ zu „Feinschliff“.
enum WeekAdvice: Equatable {
    case trackMore(days: Int)                   // zu wenige erfasste Tage für eine Aussage
    case eatMore(avg: Double, goal: Double)     // deutlich unter dem Kalorienziel
    case sleep(hours: Double)
    case protein(avg: Double, goal: Double)
    case kcalOver(by: Double)
    case kcalUnder(by: Double)                  // beim Zunehmen zu wenig gegessen
    case water(avg: Double, goal: Double)
    case training(done: Int, planned: Int)
    case move                                   // gar kein Training
    case patience(change: Double)               // Gewicht lief gegen das Ziel, alles andere passt
    case keepGoing

    init(_ w: WeekStats, _ g: WeekGoals) {
        if g.kcal > 0 {
            if w.tracked < 3 { self = .trackMore(days: w.tracked); return }
            if let k = w.kcal, k < g.kcal * 0.7 { self = .eatMore(avg: k, goal: g.kcal); return }
        }
        if let h = w.sleep, h < 6.5 { self = .sleep(hours: h); return }
        if g.kcal > 0, g.protein > 0, let p = w.protein, p < g.protein * 0.8 { self = .protein(avg: p, goal: g.protein); return }
        if g.kcal > 0, let k = w.kcal {
            if g.direction != .gain, k > g.kcal * 1.1 { self = .kcalOver(by: k - g.kcal); return }
            if g.direction == .gain, k < g.kcal * 0.9 { self = .kcalUnder(by: g.kcal - k); return }
        }
        if g.water > 0, let ml = w.water, ml < g.water * 0.8 { self = .water(avg: ml, goal: g.water); return }
        if g.planned > 0, w.trainings < g.planned { self = .training(done: w.trainings, planned: g.planned); return }
        if g.planned == 0, g.tracksTraining, w.trainings == 0 { self = .move; return }
        if let c = w.weightChange, (g.direction == .lose && c >= 0.5) || (g.direction == .gain && c <= -0.5) {
            self = .patience(change: c)
            return
        }
        self = .keepGoing
    }
}
