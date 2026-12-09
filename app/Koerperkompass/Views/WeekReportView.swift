import SwiftData
import SwiftUI

/// Seite „Wochenbericht“: die letzten 7 Tage gegen die 7 Tage davor und eine Empfehlung. Wird beim Öffnen frisch aus
/// den Einträgen gerechnet (Core/WeekReport.swift) – ohne Server und ohne KI.
struct WeekReportView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \Entry.date) private var all: [Entry]

    var body: some View {
        let r = WeekReport(all, state.profile), now = r.now, before = r.before, goals = r.goals
        let format = Date.FormatStyle.dateTime.day().month()
        List {
            Section("Empfehlung der Woche") {
                Label { Text(r.advice.text) } icon: { Image(systemName: "lightbulb.fill").foregroundStyle(Theme.orange) }
            }
            Section {
                if let w = now.weight {
                    WeekRow(title: "Gewicht", symbol: "scalemass.fill", value: "\(w.short) kg",
                            note: now.weightChange.map { String(localized: "Veränderung: \(WeekReport.signed($0)) kg") },
                            before: before.weight.map { "\($0.short) kg" })
                }
                if goals.kcal > 0 {
                    WeekRow(title: "Kalorien", symbol: "fork.knife", value: now.kcal.map { "Ø \($0.whole) kcal" } ?? "–",
                            note: String(localized: "Ziel \(goals.kcal.whole) kcal · an \(now.tracked) von 7 Tagen erfasst"),
                            before: before.kcal.map { "Ø \($0.whole) kcal" })
                    WeekRow(title: "Eiweiß", symbol: "bolt.fill", value: now.protein.map { "Ø \($0.whole) g" } ?? "–",
                            note: String(localized: "Ziel \(goals.protein.whole) g"), before: before.protein.map { "Ø \($0.whole) g" })
                }
                if goals.water > 0 {
                    WeekRow(title: "Trinken", symbol: "drop.fill", value: now.water.map { "Ø \($0.whole) ml" } ?? "–",
                            note: String(localized: "Ziel \(goals.water.whole) ml"), before: before.water.map { "Ø \($0.whole) ml" })
                }
                if let h = now.sleep {
                    WeekRow(title: "Schlaf", symbol: "bed.double.fill", value: "Ø \(h.short) h", before: before.sleep.map { "Ø \($0.short) h" })
                }
                if let s = now.steps {
                    WeekRow(title: "Schritte", symbol: "figure.walk", value: "Ø \(s.whole)", before: before.steps.map { "Ø \($0.whole)" })
                }
                if goals.tracksTraining || now.trainings > 0 {
                    WeekRow(title: "Training", symbol: "dumbbell.fill", value: "\(now.trainings)×",
                            note: goals.planned > 0 ? String(localized: "\(goals.planned)× geplant") : nil, before: "\(before.trainings)×")
                }
                WeekRow(title: "Serie", symbol: "flame.fill", value: "\(r.streak)",
                        note: String(localized: "An \(now.activeDays) von 7 Tagen mindestens eine Quest geschafft"),
                        before: String(localized: "\(before.activeDays) von 7 Tagen"))
            } header: {
                if let first = r.days.first, let last = r.days.last {
                    Text(verbatim: "\(Day.date(first).formatted(format)) – \(Day.date(last).formatted(format))")
                }
            } footer: {
                Text("Durchschnitte über die Tage mit Daten, verglichen mit den 7 Tagen davor. Alles wird auf deinem iPhone berechnet. Alle Werte sind Schätzungen und keine ärztliche Beratung.")
            }
        }
        .themed()
        .navigationTitle("Wochenbericht")
    }
}

/// Zeile des Wochenberichts: Wert der Woche, darunter Ziel bzw. Hinweis und der Wert der Vorwoche
private struct WeekRow: View {
    let title: LocalizedStringKey
    let symbol: String
    let value: String
    var note: String?
    var before: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Label(title, systemImage: symbol)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).monospacedDigit()
                if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
                if let before { Text("Vorwoche: \(before)").font(.caption).foregroundStyle(.secondary) }
            }
            .multilineTextAlignment(.trailing)
        }
    }
}

/// Abschnitt in den Einstellungen: Wochenbericht ein/aus, Wochentag und Uhrzeit
struct WeekReportSettings: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @AppStorage("weekReportOn") private var on = true
    @AppStorage("weekReportDay") private var day = 1  // Calendar-Wochentag: 1 = So … 7 = Sa
    @AppStorage("weekReportHour") private var hour = 19
    @State private var blocked = false  // Mitteilungen sind (noch) nicht erlaubt

    var body: some View {
        Section {
            Toggle("Wochenbericht", isOn: $on)
                .onChange(of: [on ? 1 : 0, day, hour]) { plan(ask: on) }
                .task { plan(ask: false) }
            if on {
                Picker("Wochentag", selection: $day) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { Text(verbatim: Calendar.current.weekdaySymbols[$0 - 1]).tag($0) }
                }
                Stepper("Um \(hour) Uhr", value: $hour, in: 6...22)
                if blocked {
                    Button("Mitteilungen erlauben", systemImage: "bell.badge") { plan(ask: true) }
                    Text("Mitteilungen sind für Körperkompass nicht erlaubt. Tippe auf „Mitteilungen erlauben“ oder schalte sie in den iOS-Einstellungen ein.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            NavigationLink("Wochenbericht ansehen") { WeekReportView() }
        } footer: {
            Text("Einmal pro Woche eine Mitteilung mit den wichtigsten Zahlen der Woche und einer Empfehlung – auf deinem iPhone berechnet, ohne Server und ohne KI. Die Zahlen stehen in der Mitteilung, also je nach iOS-Einstellung auch auf dem Sperrbildschirm.")
        }
    }

    private func plan(ask: Bool) {
        Task { blocked = !(await WeekReport.schedule(state, context, ask: ask)) }
    }
}
