import Foundation

// Reine Rechenregeln ohne SwiftData, SwiftUI und HealthKit – einzeln prüfbar (Tests unter app/KernTests).

/// Makro-Ziele in Gramm zu einem Kalorienziel. Zusammen ergeben sie nie mehr Kalorien als das Ziel:
/// Eiweiß nach Körpergewicht, Fett 30 Prozent der Kalorien (mindestens 0,8 g je kg) – beide höchstens 35 Prozent der
/// Kalorien, damit bei hohem Gewicht und niedrigem Kalorienziel nichts den Rahmen sprengt. Kohlenhydrate sind der Rest.
func macroGoals(kcal: Double, weight: Double, proteinPerKg: Double) -> (protein: Double, fat: Double, carbs: Double) {
    let protein = min(weight * proteinPerKg, kcal * 0.35 / 4).rounded()
    let fat = min(max(kcal * 0.3 / 9, weight * 0.8), kcal * 0.35 / 9).rounded()
    let carbs = max((kcal - protein * 4 - fat * 9) / 4, 0).rounded(.down)
    return (protein, fat, carbs)
}

/// Stunden aus Zeitabschnitten; was sich überschneidet, zählt nur einmal. Uhr und iPhone oder zwei Apps melden
/// dieselbe Nacht oft doppelt nach Apple Health – einfach addiert käme die doppelte Schlafdauer heraus.
func mergedHours(_ spans: [(start: Date, end: Date)]) -> Double {
    var total = 0.0, covered = Date.distantPast
    for s in spans.sorted(by: { $0.start < $1.start }) {
        let from = max(s.start, covered)
        if s.end > from { total += s.end.timeIntervalSince(from) }
        covered = max(covered, s.end)
    }
    return total / 3600
}
