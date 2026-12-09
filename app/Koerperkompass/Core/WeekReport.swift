import Foundation
import SwiftData
import UserNotifications

/// Wochenbericht: die letzten 7 Tage gegen die 7 Tage davor – Gewicht, Kalorien und Eiweiß gegen das Ziel, Trinken,
/// Schlaf, Training, Serie – und eine Empfehlung. Alles wird auf dem iPhone aus den vorhandenen Einträgen gerechnet
/// (dieselben Tageswerte wie im Kompass): kein Server, keine KI, keine Zustimmung nötig. Die Rechenregeln stehen in
/// Kern/WeekStats.swift.
struct WeekReport {
    let days: [String]     // die 7 Tage des Berichts, ältester zuerst
    let now: WeekStats
    let before: WeekStats  // Vorwoche
    let goals: WeekGoals
    let advice: WeekAdvice
    let streak: Int

    init(_ all: [Entry], _ p: Profile) {
        let span = Day.last(14), week = Array(span.suffix(7))
        let quests = QuestProgress(all, p)
        let recent = all.filter { $0.date >= span[0] && !$0.deleted }
        func on(_ module: String) -> Bool { p.modules.contains(module) }
        var s = DaySeries()
        if on("nutrition") {
            for (day, eaten) in Intake.daily(recent) {
                s.kcal[day] = eaten.kcal
                s.protein[day] = eaten.protein
            }
        }
        if on("water") {
            for day in Set(recent.filter { $0.module == "water" }.map(\.date)) { s.water[day] = hydration(recent, day) }
        }
        if on("activity") {
            s.sleep = dailyValues(recent, "activity", "sleepHours").filter { $0.value > 0 }
            s.steps = dailyValues(recent, "activity", "steps").filter { $0.value > 0 }
            // Training wie bei der Quest: mindestens 20 Minuten Training aus Apple Health …
            s.training = Set(dailyValues(recent, "activity", "workoutMinutes").filter { $0.value >= 20 }.keys)
        }
        if on("sleep") {
            for (day, hours) in dailyValues(recent, "sleep", "hours") where hours > 0 { s.sleep[day] = hours }  // eigene Angabe geht vor
        }
        // Das Gewicht braucht auch ältere Messungen als Vergleichswert
        if on("body") { s.weight = dailyValues(all, "body", "weight") }
        // … oder eine eingetragene Einheit
        if on("training") { s.training.formUnion(recent.filter { $0.module == "training" }.map(\.date)) }
        s.active = quests.activeDays

        var g = WeekGoals()
        switch p.goal {
        case .lose: g.direction = .lose
        case .gain: g.direction = .gain
        case .maintain: g.direction = .maintain
        }
        if on("nutrition") {
            g.kcal = p.kcal
            g.protein = p.protein
        }
        if on("water") { g.water = p.waterGoal }
        if let plan = p.plan { g.planned = week.filter { plan.isTrainingDay($0) }.count }
        g.tracksTraining = on("training") || p.plan != nil

        days = week
        streak = quests.streak
        now = WeekStats(s, days: week)
        before = WeekStats(s, days: Array(span.prefix(7)))
        goals = g
        advice = WeekAdvice(now, g)
    }

    /// Zahl mit Vorzeichen, z. B. „−0,4“ oder „+1,2“
    static func signed(_ v: Double) -> String { (v < 0 ? "−" : "+") + abs(v).short }

    /// Kurzfassung für die Mitteilung: die wichtigsten Zahlen der Woche
    var summary: String {
        var parts: [String] = []
        if let k = now.kcal, goals.kcal > 0 { parts.append(String(localized: "Ø \(k.whole) von \(goals.kcal.whole) kcal")) }
        if let c = now.weightChange, abs(c) >= 0.1 { parts.append(String(localized: "Gewicht \(Self.signed(c)) kg")) }
        if now.trainings > 0 { parts.append(String(localized: "\(now.trainings)× Training")) }
        if let h = now.sleep { parts.append(String(localized: "Schlaf Ø \(h.short) h")) }
        if streak > 1 { parts.append(String(localized: "Serie \(streak) Tage")) }
        return parts.joined(separator: " · ")
    }
}

extension WeekAdvice {
    /// Die Empfehlung als Satz
    var text: String {
        switch self {
        case .trackMore(let days):
            String(localized: "Du hast an \(days) von 7 Tagen Essen erfasst. Trag diese Woche an mindestens 4 Tagen ein – erst dann sagt die Auswertung etwas aus.")
        case .eatMore(let avg, let goal):
            String(localized: "Im Schnitt \(avg.whole) kcal bei einem Ziel von \(goal.whole) kcal. Fehlt etwas, trag vollständiger ein – sonst iss dich wieder an dein Ziel heran: Dauerhaft zu wenig bremst dich aus.")
        case .sleep(let hours):
            String(localized: "Nur \(hours.short) Stunden Schlaf im Schnitt. Geh diese Woche eine halbe Stunde früher ins Bett – das hilft auch gegen Heißhunger und beim Training.")
        case .protein(let avg, let goal):
            String(localized: "Eiweiß: im Schnitt \(avg.whole) g von \(goal.whole) g. Plane zu jeder Hauptmahlzeit eine Eiweißquelle ein, zum Beispiel Quark, Eier oder Hülsenfrüchte.")
        case .kcalOver(let by):
            String(localized: "Du lagst im Schnitt \(by.whole) kcal über deinem Ziel. Such dir eine Mahlzeit oder ein Getränk aus, das du diese Woche kleiner machst.")
        case .kcalUnder(let by):
            String(localized: "Du lagst im Schnitt \(by.whole) kcal unter deinem Ziel. Eine zusätzliche Zwischenmahlzeit am Tag schließt die Lücke.")
        case .water(let avg, let goal):
            String(localized: "Getrunken: im Schnitt \(avg.whole) ml von \(goal.whole) ml. Stell dir morgens eine Flasche hin oder schalte die Trinkerinnerung ein.")
        case .training(let done, let planned):
            String(localized: "\(done) von \(planned) geplanten Einheiten geschafft. Trag die nächste Einheit fest in deinen Kalender ein.")
        case .move:
            String(localized: "Diese Woche ohne Training. Zwei kurze Einheiten oder zügige Spaziergänge reichen für den Anfang.")
        case .patience(let change):
            String(localized: "Dein Gewicht lief diese Woche gegen dein Ziel (\(WeekReport.signed(change)) kg). Eine Woche ist kurz – bleib bei deinem Plan und schau auf den Trend über mehrere Wochen.")
        case .keepGoing:
            String(localized: "Starke Woche – du bist auf Kurs. Nimm dir für die neue Woche eine Sache vor, die du beibehalten willst.")
        }
    }
}

extension WeekReport {
    static let notification = "week-report"

    /// Plant die Mitteilung für den nächsten Termin neu (ersetzt die bisherige); aufgerufen beim Öffnen der App, nach
    /// Änderungen und aus den Einstellungen. Die Zahlen der Woche stehen nur drin, wenn am Tag des Berichts geplant
    /// wird – eine Mitteilung lässt sich später nicht mehr füllen, und Tage alte Zahlen wären falsch. Sonst lädt sie
    /// nur zum Bericht ein; die Seite selbst rechnet beim Öffnen immer frisch.
    /// `ask`: Erlaubnis für Mitteilungen anfragen – nur, wenn der Nutzer den Bericht gerade selbst einstellt.
    /// Ergebnis false = Mitteilungen sind nicht erlaubt.
    @MainActor static func schedule(_ state: AppState, _ context: ModelContext, ask: Bool = false) async -> Bool {
        let center = UNUserNotificationCenter.current(), d = UserDefaults.standard, cal = Calendar.current
        center.removePendingNotificationRequests(withIdentifiers: [notification, notification + "-next"])
        guard d.object(forKey: "weekReportOn") as? Bool ?? true, state.profile.isSetUp else { return true }
        if ask {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        } else {
            guard await center.notificationSettings().authorizationStatus == .authorized else { return false }
        }
        // Standard: Sonntag (Calendar-Wochentag 1) um 19 Uhr
        let match = DateComponents(hour: d.object(forKey: "weekReportHour") as? Int ?? 19, minute: 0,
                                   weekday: d.object(forKey: "weekReportDay") as? Int ?? 1)
        guard let first = cal.nextDate(after: Date(), matching: match, matchingPolicy: .nextTime),
              let second = cal.date(byAdding: .day, value: 7, to: first) else { return true }
        for (i, date) in [first, second].enumerated() {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Dein Wochenbericht 📊")
            if Day.string(date) == Day.today {
                let report = WeekReport(context.allEntries(), state.profile)
                content.body = [report.summary, "💡 " + report.advice.text].filter { !$0.isEmpty }.joined(separator: "\n")
            } else {
                content.body = String(localized: "Wie lief deine Woche? Tippe für Gewicht, Kalorien, Schlaf, Training und eine Empfehlung.")
            }
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            try? await center.add(UNNotificationRequest(identifier: i == 0 ? notification : notification + "-next", content: content,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
        return true
    }
}
