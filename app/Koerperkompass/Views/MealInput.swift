import PhotosUI
import SwiftData
import SwiftUI

/// Ein erkanntes Lebensmittel – vor dem Speichern noch änderbar
struct ParsedFood: Identifiable {
    let id = UUID()
    var meal: Meal
    var name: String
    var amount: String
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    // Getränke: Menge in ml (0 = kein Getränk), Koffein (mg), Alkohol (g); landen bei den Getränken
    var ml = 0.0
    var caffeine = 0.0
    var alcohol = 0.0
    var time = ""  // „HH:mm“, falls genannt oder ableitbar
}

extension Meal {
    /// Mahlzeit nach Uhrzeit
    static var now: Meal {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 11 ? .breakfast : h < 15 ? .lunch : h < 18 ? .snack : .dinner
    }
}

extension ParsedFood {
    /// Speichern: Essen in die Ernährung, Getränke zu den Getränken (Trinkziel ohne Alkohol, Kalorien zählen mit)
    @MainActor static func save(_ items: [ParsedFood], day: String, context: ModelContext, state: AppState) {
        for f in items {
            let name = f.amount.isEmpty ? f.name : "\(f.name) (\(f.amount))"
            // Uhrzeit: genannt, sonst jetzt (aktuelle Mahlzeit heute), sonst übliche Zeit der Mahlzeit
            let time = f.time.count == 5 ? f.time : (day == Day.today && f.meal == Meal.now ? Day.now : f.meal.defaultTime)
            if f.ml > 0 {
                context.insert(Entry(module: "water", date: day, values: [
                    "drink": "custom", "name": f.name, "ml": f.ml, "hydration": f.alcohol > 0 ? 0 : f.ml,
                    "kcal": f.kcal, "protein": f.protein, "carbs": f.carbs, "fat": f.fat, "caffeine": f.caffeine, "alcohol": f.alcohol, "time": time,
                ]))
                continue
            }
            state.addMeal([
                "meal": f.meal.rawValue, "name": name, "kcal": f.kcal, "protein": f.protein, "carbs": f.carbs, "fat": f.fat, "time": time,
            ], day: day, context)
        }
        state.changed(context)
    }
}

/// Freie Beschreibung → Lebensmittel mit Nährwerten.
/// Mit Claude (Haiku, mit Zustimmung) über den eigenen Server, sonst mit Apple Intelligence auf dem iPhone.
enum MealParser {
    /// Mahlzeiten der letzten Tage als Text – damit „das Gleiche wie gestern“ funktioniert
    static func history(_ entries: [Entry]) -> String {
        let days = Day.last(4), names = [days[3]: "heute", days[2]: "gestern", days[1]: "vorgestern"]
        return entries.filter { $0.module == "nutrition" && !$0.deleted && days.contains($0.date) }
            .sorted { ($0.date, $0.updated) < ($1.date, $1.updated) }
            .map { e in
                let n = ["kcal", "protein", "carbs", "fat"].map { "\($0) \((e.num($0) ?? 0).whole)" }.joined(separator: ", ")
                return "\(e.date) (\(names[e.date] ?? "")) \(e.text("meal") ?? ""): \(e.text("name") ?? "") – \(n)"
            }
            .joined(separator: "\n")
    }

    /// Verweist der Text auf frühere Mahlzeiten? Nur dann geht der Verlauf gleich mit.
    static func refersToHistory(_ text: String) -> Bool {
        let t = text.lowercased()
        return ["gestern", "vorgestern", "gleiche", "dasselbe", "selbe", "wie heute", "wie mittag", "wie morgens", "wie immer",
                "nochmal", "noch mal", "wieder", "wie vorhin", "wie letzt", "yesterday", "same as", "again"].contains { t.contains($0) }
    }

    /// Verlauf nur bei Bedarf: bei erkennbarem Verweis sofort, sonst wenn Claude ihn anfordert. Unklares → Rückfrage.
    @MainActor static func parse(_ text: String, state: AppState, entries: [Entry], images: [Data] = []) async throws -> [ParsedFood] {
        let full = history(entries)
        var history = refersToHistory(text) ? full : ""
        if !images.isEmpty && !(state.aiAvailable && state.aiConsent) {
            throw API.Failure(message: String(localized: "Fotos erkennt Claude auf deinem Server – dafür braucht es den Claude-Schlüssel und deine Zustimmung."))
        }
        if state.aiAvailable && state.aiConsent {
            var r: [String: Any] = [:]
            for _ in 0..<2 {
                r = try await state.api.object("POST", "/api/ai/meal", json: [
                    "text": text, "hint": Meal.now.rawValue, "now": Day.now, "history": history, "lang": Locale.current.language.languageCode?.identifier ?? "de",
                    "images": images.map { $0.base64EncodedString() },
                ])
                guard r["needHistory"] as? Bool == true, history.isEmpty, !full.isEmpty else { break }
                AppLog.add("Essen: Verlauf nachgefordert")
                history = full
            }
            if let q = r["question"] as? String, !q.isEmpty { throw API.Failure(message: "❓ " + q) }
            let meal = (r["meal"] as? String).flatMap(Meal.init(rawValue:)) ?? Meal.now
            return (r["items"] as? [[String: Any]] ?? []).map {
                ParsedFood(meal: ($0["meal"] as? String).flatMap(Meal.init(rawValue:)) ?? meal, name: $0["name"] as? String ?? "", amount: $0["amount"] as? String ?? "",
                           kcal: ($0["kcal"] as? NSNumber)?.doubleValue ?? 0, protein: ($0["protein"] as? NSNumber)?.doubleValue ?? 0,
                           carbs: ($0["carbs"] as? NSNumber)?.doubleValue ?? 0, fat: ($0["fat"] as? NSNumber)?.doubleValue ?? 0,
                           ml: ($0["ml"] as? NSNumber)?.doubleValue ?? 0, caffeine: ($0["caffeine"] as? NSNumber)?.doubleValue ?? 0,
                           alcohol: ($0["alcohol"] as? NSNumber)?.doubleValue ?? 0, time: $0["time"] as? String ?? "")
            }
        }
        if let r = await OnDevice.parseMeal(text, hint: Meal.now.rawValue, history: refersToHistory(text) ? full : "") { return r }
        throw API.Failure(message: String(localized: "Dafür braucht es Claude auf deinem Server (mit Zustimmung) oder Apple Intelligence."))
    }
}

/// Abschnitt in der Ernährung: frei beschreiben (Text oder Sprache) und häufige Lebensmittel mit einem Tipp
struct MealInputSection: View {
    let day: String
    let entries: [Entry]
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @State private var text = ""
    @State private var speech = SpeechInput()
    @State private var busy = false
    @State private var error: String?
    @State private var result: MealResult?
    @State private var askConsent = false
    @State private var photos: [UIImage] = []  // Teller, Packungen/Nährwerttabellen – bis zu 6, zusammen ausgewertet
    @State private var shot: UIImage?
    @State private var picks: [PhotosPickerItem] = []
    @State private var camera = false

    struct MealResult: Identifiable {
        let id = UUID()
        var items: [ParsedFood]
    }

    /// Häufigste Lebensmittel der letzten 60 Tage
    private var favorites: [Entry] {
        let from = Day.last(60)[0]
        let list = entries.filter { $0.module == "nutrition" && !$0.deleted && $0.date >= from && !($0.text("name") ?? "").isEmpty }
        let groups = Dictionary(grouping: list) { ($0.text("name") ?? "").lowercased() }
        return groups.values.sorted { $0.count > $1.count }.prefix(10).compactMap { $0.max { $0.updated < $1.updated } }
    }

    var body: some View {
        Section {
            HStack(alignment: .top) {
                TextField("z. B. „Zum Frühstück 2 Berliner und ein Kaffee mit Milch“", text: $text, axis: .vertical)
                    .lineLimit(1...4)
                Button {
                    Task {
                        if speech.listening { text = await speech.stop() } else { await speech.start() }
                    }
                } label: {
                    Image(systemName: speech.listening ? "stop.circle.fill" : "mic.circle.fill").font(.title2)
                        .foregroundStyle(speech.listening ? .red : .orange)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(speech.listening ? Text("Aufnahme beenden") : Text("Spracheingabe"))
                if state.aiAvailable {
                    // Kamera: jedes Foto kommt dazu; gedrückt halten → aus der Mediathek (mehrere auf einmal)
                    Menu {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Foto aufnehmen", systemImage: "camera") { camera = true } }
                        PhotosPicker(selection: $picks, maxSelectionCount: 6 - photos.count, matching: .images) { Label("Aus Mediathek", systemImage: "photo.on.rectangle") }
                    } label: { Image(systemName: "camera.circle.fill").font(.title2).foregroundStyle(.orange) }
                    primaryAction: { if UIImagePickerController.isSourceTypeAvailable(.camera) { camera = true } }
                    .buttonStyle(.plain)
                    .disabled(photos.count >= 6)
                    .accessibilityLabel(Text("Foto hinzufügen"))
                }
            }
            .onChange(of: speech.heard) { if speech.listening { text = speech.heard } }
            .onAudioStopped { if speech.listening { Task { text = await speech.stop() } } }  // Anruf: Aufnahme beenden, Text behalten
            .sheet(isPresented: $camera) { CameraPicker(image: $shot).ignoresSafeArea() }
            .onChange(of: shot) { if let shot { photos.append(shot); self.shot = nil } }
            .onChange(of: picks) {
                Task {
                    for p in picks { if let d = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: d), photos.count < 6 { photos.append(img) } }
                    picks = []
                }
            }
            if !photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(photos.indices, id: \.self) { i in
                            Image(uiImage: photos[i]).resizable().scaledToFill().frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(alignment: .topTrailing) {
                                    Button { photos.remove(at: i) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.white, .black.opacity(0.6)) }
                                        .buttonStyle(.plain).padding(2)
                                        .accessibilityLabel(Text("Foto entfernen"))
                                }
                        }
                        if photos.count < 6 && UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { camera = true } label: {
                                Image(systemName: "plus").frame(width: 64, height: 64)
                                    .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Foto aufnehmen"))
                        }
                    }
                }
                Text("Teller und Packungen – optional dazu schreiben, wie viel, z. B. „halbe Packung Skyr“.").font(.caption).foregroundStyle(.secondary)
            }
            Button(busy ? LocalizedStringKey("Wird erkannt …") : "Eintragen", systemImage: "sparkles") {
                if state.aiAvailable && !state.aiConsent && (!OnDevice.available || !photos.isEmpty) { askConsent = true } else { parse() }
            }
            .disabled((text.trimmingCharacters(in: .whitespaces).isEmpty && photos.isEmpty) || busy)
            // Fenster und Rückfrage an genau dieser Zeile: an der Section gälten sie für jede Zeile einzeln
            .sheet(item: $result) { r in MealConfirmView(result: r, day: day) { text = ""; photos = [] } }
            .alert("Beschreibung an Claude senden?", isPresented: $askConsent) {
                Button("Zustimmen") { state.aiConsent = true; parse() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Deine Beschreibung (und ggf. das Foto) wird über deinen Server an die Claude API (Anthropic, Modell Haiku) gesendet, um die Nährwerte zu schätzen.")
            }
            // Rückfragen (❓) in Orange: einfach im Textfeld ergänzen und erneut eintragen
            if let error { Text(error).font(.caption).foregroundStyle(error.hasPrefix("❓") ? .orange : .red) }
            if !favorites.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(favorites) { e in
                            // Mahlzeit wählen – die nach Uhrzeit passende steht oben
                            Menu {
                                ForEach([Meal.now] + Meal.allCases.filter { $0 != Meal.now }) { meal in
                                    Button(meal == Meal.now ? String(localized: "\(String(localized: meal.title)) (jetzt)") : String(localized: meal.title)) {
                                        var v = e.values
                                        v["meal"] = meal.rawValue
                                        v["time"] = day == Day.today && meal == Meal.now ? Day.now : meal.defaultTime
                                        v.removeValue(forKey: "photo")
                                        state.addMeal(v, day: day, context)
                                        state.changed(context)
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    }
                                }
                            } label: {
                                Text("+ \(e.text("name") ?? "")").font(.caption).lineLimit(1)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Color.orange.opacity(0.15), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        } header: { Text("Was hast du gegessen?") } footer: {
            Text("Einfach beschreiben oder sprechen – die Nährwerte werden geschätzt und du prüfst sie vor dem Speichern. Häufige Lebensmittel trägst du mit einem Tipp in die aktuelle Mahlzeit ein.")
        }
    }

    private func parse() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            // Mikrofon beenden – sonst schreibt es weiter, während erkannt wird
            if speech.listening { text = await speech.stop() }
            let input = text
            do {
                let items = try await MealParser.parse(input, state: state, entries: entries, images: photos.compactMap { $0.jpeg(maxSide: 1280, quality: 0.7) })
                guard !items.isEmpty else { throw API.Failure(message: String(localized: "Nichts erkannt – beschreib es etwas genauer.")) }
                AppLog.add("Essen erkannt: \(items.count) Lebensmittel")
                result = MealResult(items: items)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Erkannte Lebensmittel prüfen, anpassen und speichern
private struct MealConfirmView: View {
    @State var result: MealInputSection.MealResult
    let day: String
    let done: () -> Void
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach($result.items) { $item in
                    Section {
                        Picker("Mahlzeit", selection: $item.meal) {
                            ForEach(Meal.allCases) { Text($0.title).tag($0) }
                        }
                        TextField("Bezeichnung", text: $item.name)
                        TextField("Menge", text: $item.amount)
                        if item.ml > 0 { row("Menge (ml)", $item.ml) }
                        row("kcal", $item.kcal)
                        row("Eiweiß (g)", $item.protein)
                        row("Kohlenhydrate (g)", $item.carbs)
                        row("Fett (g)", $item.fat)
                    }
                }
                .onDelete { result.items.remove(atOffsets: $0) }
                Section {
                    Text("Summe: \(result.items.reduce(0) { $0 + $1.kcal }.whole) kcal").bold()
                } footer: {
                    Text("Geschätzte Werte – bitte prüfen. Zum Entfernen nach links wischen.")
                }
            }
            .navigationTitle("Prüfen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { save() }.disabled(result.items.isEmpty)
                }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            TextField("0", value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }

    private func save() {
        ParsedFood.save(result.items, day: day, context: context, state: state)
        done()
        dismiss()
    }
}
