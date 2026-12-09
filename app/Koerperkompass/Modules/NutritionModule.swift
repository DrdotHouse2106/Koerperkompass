import Charts
import PhotosUI
import SwiftUI

/// Ernährung: Tagesziele, Ringe für Eiweiß/Kohlenhydrate/Fett, 7-Tage-Diagramm, Tagebuch, optional Foto.
struct NutritionModule: AppModule {
    let id = "nutrition"
    let name: LocalizedStringResource = "Ernährung"
    let symbol = "fork.knife"
    let fields = [
        Field(key: "kcal", name: "Energie", unit: "kcal", agg: .sum),
        Field(key: "protein", name: "Eiweiß", unit: "g", agg: .sum),
        Field(key: "carbs", name: "Kohlenhydrate", unit: "g", agg: .sum),
        Field(key: "fat", name: "Fett", unit: "g", agg: .sum),
    ]

    func tile(_ entries: [Entry]) -> AnyView { AnyView(NutritionTile(entries: entries)) }
    func detail(_ entries: [Entry]) -> AnyView { AnyView(NutritionDetail(entries: entries)) }
}

enum Meal: String, CaseIterable, Identifiable {
    case breakfast, lunch, dinner, snack
    var id: String { rawValue }
    /// Übliche Uhrzeit, wenn keine genannt wurde
    var defaultTime: String { ["breakfast": "08:00", "lunch": "12:30", "snack": "15:30", "dinner": "18:30"][rawValue] ?? "12:00" }
    var title: LocalizedStringResource {
        switch self {
        case .breakfast: "Frühstück"
        case .lunch: "Mittagessen"
        case .dinner: "Abendessen"
        case .snack: "Snack"
        }
    }
}

/// Nährwerte aus Essen und Getränken (Bier, Saft, Cappuccino …). Die eine Stelle dafür: Kachel, Tagebuch, Quests,
/// Coach, Kompass und Wochenbericht rechnen alle hiermit, damit überall dieselbe Zahl steht.
struct Intake {
    var kcal = 0.0, protein = 0.0, carbs = 0.0, fat = 0.0

    fileprivate mutating func add(_ e: Entry) {
        let v = e.values
        func n(_ key: String) -> Double { (v[key] as? NSNumber)?.doubleValue ?? 0 }
        kcal += n("kcal"); protein += n("protein"); carbs += n("carbs"); fat += n("fat")
    }

    fileprivate static func counts(_ e: Entry) -> Bool { !e.deleted && (e.module == "nutrition" || e.module == "water") }

    /// Summe eines Tages
    init(_ entries: [Entry], day: String) {
        for e in entries where e.date == day && Self.counts(e) { add(e) }
    }

    private init() {}

    /// Tagessummen über mehrere Tage (Tag → Summe) – nur Tage, an denen Essen erfasst wurde: Ein Tag, an dem nur
    /// ein Kaffee eingetragen ist, wäre sonst ein Tag mit 5 kcal.
    static func daily(_ entries: [Entry]) -> [String: Intake] {
        var out: [String: Intake] = [:]
        let tracked = Set(entries.filter { $0.module == "nutrition" && !$0.deleted }.map(\.date))
        for e in entries where tracked.contains(e.date) && counts(e) { out[e.date, default: Intake()].add(e) }
        return out
    }
}

private struct MacroRings: View {
    let entries: [Entry]
    let day: String
    var size: CGFloat = 44
    @Environment(AppState.self) private var state
    var body: some View {
        let t = Intake(entries, day: day), p = state.profile
        HStack(spacing: size / 3) {
            Ring(progress: t.protein / max(p.protein, 1), color: .blue, label: "Eiweiß", size: size)
            Ring(progress: t.carbs / max(p.carbs, 1), color: .orange, label: "Kohlenh.", size: size)
            Ring(progress: t.fat / max(p.fat, 1), color: .pink, label: "Fett", size: size)
        }
    }
}

private struct NutritionTile: View {
    let entries: [Entry]
    @Environment(AppState.self) private var state
    var body: some View {
        TileCard(module: NutritionModule()) {
            Text("\(Intake(entries, day: Day.today).kcal.whole) / \(state.profile.kcal.whole) kcal").font(.headline)
            MacroRings(entries: entries, day: Day.today, size: 34)
        }
    }
}

private struct NutritionDetail: View {
    let entries: [Entry]
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @State private var date = Date()
    @State private var adding: Meal?
    @State private var editing: Entry?
    private var day: String { Day.string(date) }

    var body: some View {
        let t = Intake(entries, day: day)
        List {
            Section {
                DatePicker("Tag", selection: $date, in: ...Date(), displayedComponents: .date)
                VStack(spacing: 12) {
                    Text("\(t.kcal.whole) von \(state.profile.kcal.whole) kcal").font(.title2.bold())
                    MacroRings(entries: entries, day: day, size: 64)
                    Text("Eiweiß \(t.protein.whole)/\(state.profile.protein.whole) g · KH \(t.carbs.whole)/\(state.profile.carbs.whole) g · Fett \(t.fat.whole)/\(state.profile.fat.whole) g")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            MealInputSection(day: day, entries: entries)
            Section {
                NavigationLink("Mein Plan – Ziele, BMI und Makros") { GoalsView() }
            }
            Section("Letzte 7 Tage") {
                Chart {
                    ForEach(Day.last(7), id: \.self) { d in
                        BarMark(x: .value("Tag", Day.date(d), unit: .day), y: .value("kcal", Intake(entries, day: d).kcal))
                    }
                    RuleMark(y: .value("Ziel", state.profile.kcal))
                        .lineStyle(StrokeStyle(dash: [4]))
                        .foregroundStyle(.secondary)
                }
                .frame(height: 180)
            }
            let drinks = entries.filter { $0.module == "water" && $0.date == day && !$0.deleted }
            if !drinks.isEmpty {
                Section("Getränke") {
                    EntryRows(entries: drinks) { e in "\(e.text("name") ?? "") · \((e.num("kcal") ?? 0).whole) kcal" }
                }
            }
            ForEach(Meal.allCases) { meal in
                Section {
                    EntryRows(entries: entries.filter { $0.module == "nutrition" && $0.date == day && $0.text("meal") == meal.rawValue },
                              row: { e in "\(e.text("name") ?? "–") · \((e.num("kcal") ?? 0).whole) kcal" },
                              onTap: { editing = $0 })
                    Button("Hinzufügen", systemImage: "plus") { adding = meal }
                } header: { Text(meal.title) }
            }
        }
        .sheet(item: $adding) { meal in FoodEditor(meal: meal, day: day) }
        // Eintrag antippen → bearbeiten (Bezeichnung, Nährwerte, Mahlzeit)
        .sheet(item: $editing) { e in FoodEditor(meal: .snack, day: e.date, entry: e) }
    }
}

/// Eintrag anlegen oder einen vorhandenen bearbeiten – von Hand oder per Foto (Schätzung über Claude, falls auf dem
/// Server eingerichtet)
private struct FoodEditor: View {
    let day: String
    let entry: Entry?  // wird bearbeitet statt neu angelegt
    @State private var meal: Meal
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var image: UIImage?
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    @State private var askConsent = false
    @State private var busy = false
    @State private var error: String?

    init(meal: Meal, day: String, entry: Entry? = nil) {
        self.day = day
        self.entry = entry
        _meal = State(initialValue: entry?.text("meal").flatMap { Meal(rawValue: $0) } ?? meal)
        _name = State(initialValue: entry?.text("name") ?? "")
        _kcal = State(initialValue: entry?.num("kcal"))
        _protein = State(initialValue: entry?.num("protein"))
        _carbs = State(initialValue: entry?.num("carbs"))
        _fat = State(initialValue: entry?.num("fat"))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if entry != nil {
                        Picker("Mahlzeit", selection: $meal) { ForEach(Meal.allCases) { Text($0.title).tag($0) } }
                    }
                    TextField("Bezeichnung", text: $name)
                    TextField("Kalorien (kcal)", value: $kcal, format: .number).keyboardType(.decimalPad)
                    TextField("Eiweiß (g)", value: $protein, format: .number).keyboardType(.decimalPad)
                    TextField("Kohlenhydrate (g)", value: $carbs, format: .number).keyboardType(.decimalPad)
                    TextField("Fett (g)", value: $fat, format: .number).keyboardType(.decimalPad)
                }
                Section {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 200)
                    }
                    PhotosPicker("Foto auswählen", selection: $pick, matching: .images)
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Foto aufnehmen", systemImage: "camera") { camera = true }
                    }
                    if image != nil && state.aiAvailable {
                        Button(busy ? LocalizedStringKey("Schätze …") : "Nährwerte schätzen", systemImage: "sparkles") {
                            if state.aiConsent { estimate() } else { askConsent = true }
                        }
                        .disabled(busy)
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                } header: { Text("Foto (optional)") } footer: {
                    if state.aiAvailable { Text("Die Schätzung ist nur ein Anhaltspunkt – bitte prüfen.") }
                }
            }
            .navigationTitle(Text(meal.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Sichern", action: save).disabled(name.isEmpty && kcal == nil) }
            }
            .onChange(of: pick) {
                Task {
                    if let data = try? await pick?.loadTransferable(type: Data.self) { image = UIImage(data: data) }
                }
            }
            .sheet(isPresented: $camera) { CameraPicker(image: $image).ignoresSafeArea() }
            .alert("Foto an Claude senden?", isPresented: $askConsent) {
                Button("Zustimmen") { state.aiConsent = true; estimate() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Das Foto wird über deinen Server an die Claude API (Anthropic) gesendet, um die Nährwerte zu schätzen. Du kannst die Zustimmung in den Einstellungen widerrufen.")
            }
        }
    }

    private func estimate() {
        guard let jpeg = image?.jpeg(maxSide: 1024, quality: 0.7) else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                let r = try await state.api.object("POST", "/api/ai/photo", json: ["image": jpeg.base64EncodedString(), "lang": Locale.current.language.languageCode?.identifier ?? "de"])
                if let n = r["name"] as? String, name.isEmpty { name = n }
                kcal = (r["kcal"] as? NSNumber)?.doubleValue
                protein = (r["protein"] as? NSNumber)?.doubleValue
                carbs = (r["carbs"] as? NSNumber)?.doubleValue
                fat = (r["fat"] as? NSNumber)?.doubleValue
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func save() {
        var v = entry?.values ?? [:]  // beim Bearbeiten bleiben Uhrzeit, Foto und alles Übrige erhalten
        v["meal"] = meal.rawValue
        v["name"] = name
        for (k, x) in [("kcal", kcal), ("protein", protein), ("carbs", carbs), ("fat", fat)] {
            if let x { v[k] = x } else { v.removeValue(forKey: k) }
        }
        if let thumb = image?.jpeg(maxSide: 320, quality: 0.5) { v["photo"] = thumb.base64EncodedString() }
        if let entry {
            entry.values = v
            entry.touch()
        } else {
            state.addMeal(v, day: day, context)
        }
        state.changed(context)
        dismiss()
    }
}

/// Kamera über UIImagePickerController
struct CameraPicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = info[.originalImage] as? UIImage
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

extension UIImage {
    /// Verkleinert und als JPEG – spart Speicher und Übertragung
    func jpeg(maxSide: CGFloat, quality: CGFloat) -> Data? {
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
            .jpegData(compressionQuality: quality)
    }
}
