import XCTest
@testable import Kern

final class RechnenTests: XCTestCase {
    func testMakrosBleibenImKalorienziel() {
        // Hohes Gewicht, niedriges Ziel: früher ergaben die Makros zusammen deutlich mehr als das Kalorienziel
        for (kcal, weight) in [(1200.0, 130.0), (1500.0, 120.0), (2000.0, 75.0), (3200.0, 60.0), (1800.0, 95.0)] {
            for perKg in [1.6, 1.8] {
                let m = macroGoals(kcal: kcal, weight: weight, proteinPerKg: perKg)
                XCTAssertLessThanOrEqual(m.protein * 4 + m.fat * 9 + m.carbs * 4, kcal, "\(kcal) kcal, \(weight) kg")
                XCTAssertGreaterThan(m.carbs, 0)
            }
        }
    }

    func testMakrosImNormalfallWieBisher() {
        let m = macroGoals(kcal: 2000, weight: 75, proteinPerKg: 1.8)
        XCTAssertEqual(m.protein, 135)
        XCTAssertEqual(m.fat, 67)
        XCTAssertEqual(m.carbs, 214)
    }

    func testSchlafZaehltUeberschneidungenNurEinmal() {
        let t = Date(timeIntervalSince1970: 1_700_000_000)
        func span(_ from: Double, _ to: Double) -> (start: Date, end: Date) { (t.addingTimeInterval(from * 3600), t.addingTimeInterval(to * 3600)) }
        XCTAssertEqual(mergedHours([]), 0)
        XCTAssertEqual(mergedHours([span(0, 8)]), 8, accuracy: 0.001)
        // Uhr und iPhone melden dieselbe Nacht
        XCTAssertEqual(mergedHours([span(0, 8), span(0.5, 7.5)]), 8, accuracy: 0.001)
        // Schlafphasen hintereinander, dazu ein Mittagsschlaf – unsortiert
        XCTAssertEqual(mergedHours([span(14, 15), span(0, 3), span(3, 6), span(5, 7)]), 8, accuracy: 0.001)
    }
}

final class WochenberichtTests: XCTestCase {
    private let days = (1...7).map { "2026-12-0\($0)" }

    private func series(kcal: Double = 2000, protein: Double = 130, tracked: Int = 7) -> DaySeries {
        var s = DaySeries()
        for d in days.prefix(tracked) {
            s.kcal[d] = kcal
            s.protein[d] = protein
        }
        return s
    }

    private var goals: WeekGoals {
        var g = WeekGoals()
        g.kcal = 2000
        g.protein = 130
        g.water = 2500
        g.tracksTraining = false
        return g
    }

    func testDurchschnitteNurUeberTageMitDaten() {
        var s = DaySeries()
        s.kcal = [days[0]: 1800, days[2]: 2200, "2026-11-30": 5000]
        s.sleep = [days[1]: 6, days[2]: 8]
        s.training = [days[0], days[6], "2026-11-29"]
        let w = WeekStats(s, days: days)
        XCTAssertEqual(w.tracked, 2)
        XCTAssertEqual(w.kcal, 2000)
        XCTAssertEqual(w.sleep, 7)
        XCTAssertEqual(w.trainings, 2)
        XCTAssertNil(w.water)
        XCTAssertNil(w.weight)
    }

    func testGewichtVergleichtMitLetzterMessungDavor() {
        var s = DaySeries()
        s.weight = ["2026-11-20": 83, "2026-11-28": 82.5, days[1]: 82.2, days[5]: 81.9]
        let w = WeekStats(s, days: days)
        XCTAssertEqual(w.weight, 81.9)
        XCTAssertEqual(w.weightChange ?? 0, -0.6, accuracy: 0.001)
        // Ohne ältere Messung: gegen die erste der Woche; mit nur einer Messung keine Veränderung
        s.weight = [days[1]: 82.2, days[5]: 81.9]
        XCTAssertEqual(WeekStats(s, days: days).weightChange ?? 0, -0.3, accuracy: 0.001)
        s.weight = [days[5]: 81.9]
        XCTAssertNil(WeekStats(s, days: days).weightChange)
    }

    func testEmpfehlungNachRangfolge() {
        // zu wenige erfasste Tage gehen vor
        XCTAssertEqual(WeekAdvice(WeekStats(series(tracked: 2), days: days), goals), .trackMore(days: 2))
        // deutlich zu wenig gegessen
        XCTAssertEqual(WeekAdvice(WeekStats(series(kcal: 1200), days: days), goals), .eatMore(avg: 1200, goal: 2000))
        // Schlaf vor Eiweiß
        var s = series(protein: 80)
        s.sleep = [days[0]: 6, days[1]: 6]
        XCTAssertEqual(WeekAdvice(WeekStats(s, days: days), goals), .sleep(hours: 6))
        XCTAssertEqual(WeekAdvice(WeekStats(series(protein: 80), days: days), goals), .protein(avg: 80, goal: 130))
        // über dem Kalorienziel – beim Zunehmen ist das kein Problem, dort zählt zu wenig
        XCTAssertEqual(WeekAdvice(WeekStats(series(kcal: 2400), days: days), goals), .kcalOver(by: 400))
        var gain = goals
        gain.direction = .gain
        XCTAssertEqual(WeekAdvice(WeekStats(series(kcal: 2400), days: days), gain), .keepGoing)
        XCTAssertEqual(WeekAdvice(WeekStats(series(kcal: 1700), days: days), gain), .kcalUnder(by: 300))
        // alles im Rahmen
        XCTAssertEqual(WeekAdvice(WeekStats(series(), days: days), goals), .keepGoing)
    }

    func testEmpfehlungTrinkenTrainingGewicht() {
        var s = series()
        s.water = [days[0]: 1500, days[1]: 1500]
        XCTAssertEqual(WeekAdvice(WeekStats(s, days: days), goals), .water(avg: 1500, goal: 2500))
        s.water = [:]
        var g = goals
        g.planned = 3
        s.training = [days[0]]
        XCTAssertEqual(WeekAdvice(WeekStats(s, days: days), g), .training(done: 1, planned: 3))
        g.planned = 0
        g.tracksTraining = true
        s.training = []
        XCTAssertEqual(WeekAdvice(WeekStats(s, days: days), g), .move)
        // Gewicht gegen das Ziel gelaufen, sonst alles in Ordnung → Geduld
        g.tracksTraining = false
        g.direction = .lose
        s.weight = ["2026-11-28": 82, days[6]: 82.8]
        guard case .patience(let change) = WeekAdvice(WeekStats(s, days: days), g) else { return XCTFail("erwartet: Geduld") }
        XCTAssertEqual(change, 0.8, accuracy: 0.001)
    }

    func testOhneErnaehrungsmodulKeineEssensEmpfehlung() {
        var g = WeekGoals()
        g.tracksTraining = false
        XCTAssertEqual(WeekAdvice(WeekStats(DaySeries(), days: days), g), .keepGoing)
    }
}
