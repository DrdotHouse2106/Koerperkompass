import CryptoKit
import Foundation
import SwiftData
import UIKit

/// Zentraler Zustand: Verbindung, Profil, Zustimmungen und Abgleich mit dem Server.
@Observable @MainActor final class AppState {
    private let defaults = UserDefaults.standard

    var server: String { didSet { defaults.set(server, forKey: "server") } }
    var token: String? { didSet { Keychain.set("token", token) } }
    var demo: Bool { didSet { defaults.set(demo, forKey: "demo") } }
    var profile: Profile {
        didSet {
            defaults.set(try? JSONEncoder().encode(profile), forKey: "profile")
            profileDirty = true
            if !syncing { Task { await pushProfile() } }
        }
    }
    /// Zustimmung 1: Health-Daten dürfen an den eigenen Server gehen
    var healthUpload: Bool { didSet { defaults.set(healthUpload, forKey: "healthUpload") } }
    /// Zustimmung 2: Daten dürfen zur Analyse an die Claude API gehen (über den eigenen Server)
    var aiConsent: Bool { didSet { defaults.set(aiConsent, forKey: "aiConsent") } }
    /// Nur auf diesem iPhone speichern: keine Einträge, kein Profil, keine Protokolle auf dem Server.
    /// Der Server dient dann nur noch als Durchgang zu Claude und für die Stimme.
    var localOnly: Bool { didSet { defaults.set(localOnly, forKey: "localOnly") } }
    /// Apple Health wurde verbunden (Freigabe-Dialog wurde gezeigt)
    var healthEnabled: Bool { didSet { defaults.set(healthEnabled, forKey: "healthEnabled") } }

    var aiAvailable = false
    var ttsAvailable = false
    var reelkochAvailable = false
    var serverVersion = ""
    var syncError: String?
    var pendingLink: URL?
    /// Ende-zu-Ende-Verschlüsselung aktiv, aber Schlüssel fehlt (z. B. neues Gerät) → Passwort abfragen
    var vaultLocked = Vault.locked
    /// Wiederherstellungsschlüssel der automatisch eingerichteten Verschlüsselung, bis der Nutzer ihn gesichert hat
    var pendingRecovery: String? = Keychain.get("vaultRecovery") {
        didSet { Keychain.set("vaultRecovery", pendingRecovery) }
    }
    private var pendingProfile: Data?  // verschlüsseltes Profil vom Server, bis der Tresor entsperrt ist
    private var lastRev: Int64 { didSet { defaults.set(lastRev, forKey: "lastRev") } }
    private var profileDirty = false
    private var syncing = false
    private var syncAgain = false  // Änderung während eines laufenden Abgleichs → danach erneut abgleichen
    private var syncTask: Task<Void, Never>?  // wartender Abgleich nach einer Änderung (siehe changed)

    init() {
        server = defaults.string(forKey: "server") ?? ""
        token = Keychain.get("token")
        demo = defaults.bool(forKey: "demo")
        profile = (defaults.data(forKey: "profile")).flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
        healthUpload = defaults.bool(forKey: "healthUpload")
        aiConsent = defaults.bool(forKey: "aiConsent")
        healthEnabled = defaults.bool(forKey: "healthEnabled")
        localOnly = defaults.bool(forKey: "localOnly")
        lastRev = Int64(defaults.integer(forKey: "lastRev"))
        profileDirty = defaults.bool(forKey: "profileDirty")
    }

    var isConnected: Bool { demo || token != nil }
    var api: API { API(server: server, token: token) }
    var activeModules: [any AppModule] { allModules.filter { profile.modules.contains($0.id) } }

    // MARK: Verbindung

    /// Koppelt die App mit dem Server und übernimmt ein eventuell vorhandenes Profil.
    func connect(server: String, code: String, context: ModelContext) async throws {
        let api = API(server: API.normalize(server))
        let status = try await api.status()
        let res = try await api.object("POST", "/api/pair", json: ["code": code, "name": "", "device": UIDevice.current.name])
        guard let token = res["token"] as? String else { throw API.Failure(message: String(localized: "Kopplung fehlgeschlagen")) }
        reset(context)
        self.server = api.server
        self.token = token
        aiAvailable = status.ai
            ttsAvailable = status.tts ?? false; reelkochAvailable = status.reelkoch ?? false
        serverVersion = status.version
        // Tresor auf dem Server? Dann gehört er zu diesem Konto: Der Schlüssel kommt aus dem iCloud-Schlüsselbund,
        // sonst braucht dieses Gerät Passwort oder Wiederherstellungsschlüssel, bevor es Daten lesen kann
        if let box = try? await vaultBox() { await adoptVault(box) }
        if let data = try? await self.api.call("GET", "/api/profile") {
            if let p = decodeProfile(data) { applyServerProfile(p) } else { pendingProfile = data }
        }
        await sync(context)
    }

    func startDemo(_ context: ModelContext) {
        reset(context)
        demo = true
        Demo.fill(context, state: self)
    }

    /// Trennt die Verbindung und löscht alle lokalen Daten (die Daten auf dem Server bleiben erhalten).
    func reset(_ context: ModelContext) {
        try? context.delete(model: Entry.self)
        try? context.save()
        Speaker.clearCache()  // vorgelesene Coach-Antworten des bisherigen Kontos
        // Der Schlüssel bleibt im iCloud-Schlüsselbund: Löschen nähme ihn auch den anderen eigenen Geräten. Vergessen wird
        // nur, welcher Tresor zu dieser Kopplung gehört – beim nächsten Koppeln stellt adoptVault das neu fest.
        Vault.enabled = false
        Vault.current = ""
        vaultLocked = false
        pendingProfile = nil
        token = nil
        demo = false
        lastRev = 0
        syncing = true
        profile = Profile()
        syncing = false
        profileDirty = false
        aiAvailable = false
        healthUpload = false
        aiConsent = false
    }

    // MARK: Abgleich

    /// Überträgt geänderte Einträge und holt neue vom Server. Ohne Netz bleibt alles lokal und wird später nachgeholt.
    func sync(_ context: ModelContext) async {
        guard !demo, token != nil else { return }
        guard !syncing else { syncAgain = true; AppLog.add("Abgleich läuft schon – wird danach wiederholt"); return }
        syncing = true
        defer {
            syncing = false
            if syncAgain { syncAgain = false; Task { await sync(context) } }
            Task { await AppLog.flush(api) }
        }
        do {
            let status = try await api.status()
            aiAvailable = status.ai
            ttsAvailable = status.tts ?? false; reelkochAvailable = status.reelkoch ?? false
            serverVersion = status.version
            if localOnly { syncError = nil; return }  // Daten bleiben auf dem iPhone
            // Verschlüsselung ist Pflicht: Solange dieser Kopplung kein Tresor zugeordnet ist, den Tresor des Kontos
            // übernehmen oder neu anlegen. Das gilt nach jedem Koppeln neu (kein gemerktes „schon geprüft“) und für
            // Altbestände, deren Schlüssel noch im gemeinsamen Schlüsselbund-Eintrag liegt.
            if !Vault.enabled || Vault.current == nil {
                if let box = try await vaultBox() { await adoptVault(box) } else { _ = try await enableVault(password: nil, context) }
            }
            if Vault.locked { vaultLocked = true; syncError = String(localized: "Verschlüsselt – bitte Passwort eingeben"); return }

            let dirty = try context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.dirty }))
            AppLog.add("Abgleich: \(dirty.count) zu senden, seit rev \(lastRev)" + dirty.prefix(20).map { "\n  ↑ " + AppLog.describe($0) }.joined())
            // Senden in Blöcken (höchstens 100 Einträge und rund 4 MB je Anfrage) statt alles auf einmal – ein großer
            // Rückstand, etwa nach dem Einschalten der Verschlüsselung, scheitert sonst als Ganzes an Zeitlimit oder Größe.
            // „dirty“ fällt erst, wenn der jeweilige Block angekommen ist.
            var blocks: [[Entry]] = [[]], size = 0
            for e in dirty {
                if !blocks[blocks.count - 1].isEmpty && (blocks[blocks.count - 1].count >= 100 || size + e.data.count > 3_000_000) {
                    blocks.append([])
                    size = 0
                }
                blocks[blocks.count - 1].append(e)
                size += e.data.count
            }
            for block in blocks where !block.isEmpty {
                let sent = block.map { ($0, $0.updated) }
                _ = try await api.call("POST", "/api/entries", json: block.map { Vault.sealEntry($0.json) })
                for (e, updated) in sent where e.updated == updated { e.dirty = false }
            }

            // Holen in Seiten: jede Seite eintragen und speichern, erst dann den Stand (lastRev) weitersetzen. Bricht der
            // Abgleich ab oder schlägt das Speichern fehl, wird die Seite beim nächsten Mal erneut geholt statt übersprungen.
            var more = true
            while more {
                let json = try JSONSerialization.jsonObject(with: try await api.call("GET", "/api/entries?since=\(lastRev)&limit=200"))
                let page = json as? [String: Any]  // ältere Server kennen „limit“ nicht und schicken alles als Liste
                let pulled = (page?["entries"] ?? json) as? [[String: Any]] ?? []
                var next = (page?["next"] as? NSNumber)?.int64Value ?? lastRev
                more = page?["more"] as? Bool ?? false
                AppLog.add("Abgleich: \(pulled.count) vom Server" + pulled.prefix(20).map { r in
                    "\n  ↓ \(r["module"] ?? "")/\(String(describing: r["id"] ?? "").prefix(8)) upd=\(r["updated"] ?? "-") rev=\(r["rev"] ?? "-")\((r["deleted"] as? Bool) == true ? " gelöscht" : "")"
                }.joined())
                for r in pulled {
                    next = max(next, (r["rev"] as? NSNumber)?.int64Value ?? 0)
                    guard let id = r["id"] as? String, let module = r["module"] as? String else { continue }
                    let updated = (r["updated"] as? NSNumber)?.int64Value ?? 0
                    let e = context.entry(id) ?? {
                        let e = Entry(id: id, module: module, values: [:], dirty: false)
                        e.updated = 0
                        context.insert(e)
                        return e
                    }()
                    guard updated >= e.updated, !e.dirty else { continue }
                    // Verschlüsselte Inhalte entschlüsseln; lässt sich etwas nicht öffnen, bleibt der lokale Stand
                    let values = Vault.open(r["data"]) as? [String: Any]
                    if values == nil && r["data"] is String {
                        // Verschlüsselt, aber hier noch kein Schlüssel (Tresor auf einem anderen Gerät eingeschaltet) → Passwort abfragen
                        if !Vault.enabled { Vault.enabled = true }
                        vaultLocked = Vault.locked
                        AppLog.add("Abgleich: Eintrag nicht entschlüsselbar")
                        continue
                    }
                    e.module = module
                    e.date = r["date"] as? String ?? e.date
                    e.values = values ?? [:]
                    e.deleted = r["deleted"] as? Bool ?? false
                    e.updated = updated
                    e.dirty = false
                }
                try context.save()
                if next <= lastRev { more = false }  // kein Fortschritt gemeldet: nicht endlos dieselbe Seite holen
                lastRev = max(lastRev, next)
            }
            await pushProfile()
            await pushCard(context)
            await ClaudeShare.sync(self, context)  // Claude-Connector: Kurzfassung erneuern, Einträge aus Claude übernehmen
            await Telemetry.send(context, api: api, profileName: profile.name)  // nur wenn freiwillig eingeschaltet
            syncError = nil
            AppLog.add("Abgleich fertig")
        } catch {
            syncError = error.localizedDescription
            AppLog.add("Abgleich FEHLER: \(error.localizedDescription)")
        }
    }

    /// Spielerkarte für Freunde hochladen – nur Spielwerte, keine Gesundheitsdaten
    func pushCard(_ context: ModelContext) async {
        guard !demo, !localOnly, token != nil else { return }
        let p = QuestProgress(context.allEntries(), profile)
        let card: [String: Any] = [
            "name": profile.name ?? "", "level": p.level, "xp": p.xp, "streak": p.streak,
            "rank": String(localized: p.rank), "class": String(localized: p.characterClass),
            "workouts": p.workouts, "badges": p.badges(profile).filter(\.unlocked).count,
            "week": ["start": Day.weekStart, "quests": p.weekQuests, "xp": p.weekXP],
            "showFriends": profile.showFriends == true, "visible": profile.visible == true,
        ]
        _ = try? await api.call("PUT", "/api/card", json: card)
    }

    private func pushProfile() async {
        defaults.set(profileDirty, forKey: "profileDirty")
        guard profileDirty, !demo, !localOnly, token != nil, let data = try? JSONEncoder().encode(profile),
              let plain = try? JSONSerialization.jsonObject(with: data) else { return }
        let json: Any = Vault.enabled ? ["enc": Vault.seal(plain)] : plain  // mit Tresor nur verschlüsselt
        if Vault.locked { return }
        if (try? await api.call("PUT", "/api/profile", json: json)) != nil {
            profileDirty = false
            defaults.set(false, forKey: "profileDirty")
        }
    }

    /// Nach jeder Änderung: sofort lokal speichern; abgeglichen wird erst nach 2 Sekunden Ruhe. Mehrere Änderungen
    /// kurz hintereinander (Getränke abhaken, Sätze eintragen) ergeben so einen Abgleich statt einen je Tipp.
    func changed(_ context: ModelContext) {
        for e in context.insertedModelsArray.compactMap({ $0 as? Entry }) { AppLog.add("neu " + AppLog.describe(e)) }
        for e in context.changedModelsArray.compactMap({ $0 as? Entry }) { AppLog.add("geändert " + AppLog.describe(e)) }
        do { try context.save() } catch { AppLog.add("Speichern FEHLER: \(error.localizedDescription)") }
        syncTask?.cancel()
        syncTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            syncTask = nil  // ab hier läuft der Abgleich: eine weitere Änderung darf ihn nicht mehr abbrechen
            await sync(context)
            _ = await WeekReport.schedule(self, context)  // Zahlen im Wochenbericht auf dem neuen Stand halten
        }
    }

    /// App geht in den Hintergrund: einen noch wartenden Abgleich sofort starten statt ihn zu verlieren
    func flushSync(_ context: ModelContext) {
        guard let waiting = syncTask else { return }
        waiting.cancel()
        syncTask = nil
        Task { await sync(context) }
    }

    /// Speicherort umschalten. An: gespeicherte Daten auf dem Server löschen. Aus: alles wieder hochladen.
    func setLocalOnly(_ on: Bool, _ context: ModelContext) async throws {
        if on {
            if !demo { _ = try await api.call("DELETE", "/api/data") }
            localOnly = true
        } else {
            localOnly = false
            for e in context.allEntries() where e.module != "coachlog" || CoachLog.enabled { e.dirty = true }
            lastRev = 0
            profileDirty = true
            changed(context)
        }
    }

    // MARK: Verschlüsselung (Tresor)

    /// Profil vom Server lesen – auch verschlüsselt ({"enc": "…"})
    private func decodeProfile(_ data: Data) -> Profile? {
        if let p = try? JSONDecoder().decode(Profile.self, from: data) { return p }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], obj["enc"] != nil,
              let plain = Vault.open(obj["enc"]), let d = try? JSONSerialization.data(withJSONObject: plain) else { return nil }
        return try? JSONDecoder().decode(Profile.self, from: d)
    }

    private func applyServerProfile(_ p: Profile) {
        syncing = true
        profile = p
        syncing = false
        profileDirty = false
    }

    /// Tresor-Angaben des Kontos vom Server; nil = es gibt noch keinen. Unlesbare Angaben sind ein Fehler,
    /// damit nie ein vorhandener Tresor für „keiner“ gehalten und überschrieben wird.
    private func vaultBox() async throws -> Vault.Box? {
        let data = try await api.call("GET", "/api/vault")
        if (try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]).isEmpty { return nil }
        return try JSONDecoder().decode(Vault.Box.self, from: data)
    }

    private func requireVaultBox() async throws -> Vault.Box {
        guard let box = try await vaultBox() else { throw API.Failure(message: String(localized: "Auf dem Server liegt kein Schlüssel für dieses Konto.")) }
        return box
    }

    /// Tresor des Kontos dieser Kopplung zuordnen. Der Schlüssel liegt im Schlüsselbund unter der Kennung genau dieses
    /// Tresors; fehlt er dort, ist die App gesperrt, bis Passwort oder Wiederherstellungsschlüssel eingegeben sind.
    private func adoptVault(_ box: Vault.Box) async {
        let id = Vault.id(box)
        if Vault.key(for: id) == nil, let old = Vault.legacyKey {
            // Altbestand: ein gemeinsamer Schlüsselbund-Eintrag für alle Konten. Nur übernehmen, wenn der Schlüssel
            // nachweislich zu diesem Konto gehört, also das verschlüsselte Profil auf dem Server öffnet.
            switch await opensProfile(old) {
            case true?: Vault.store(old, for: id)
            case nil where Vault.current == nil && Vault.enabled: return  // noch nicht prüfbar – beim nächsten Abgleich erneut
            default: break
            }
        }
        Vault.current = id
        Vault.enabled = true
        vaultLocked = Vault.locked
        // Ein noch nicht gesicherter Wiederherstellungsschlüssel gilt nur, wenn er zu genau diesem Tresor gehört
        // (z. B. nach unterbrochenem Einrichten kann er von einem Tresor stammen, der nie auf dem Server ankam)
        if let r = Keychain.get("vaultRecovery") { pendingRecovery = Vault.unlock(box, recovery: r) != nil ? r : nil }
    }

    /// Öffnet dieser Schlüssel das verschlüsselte Profil auf dem Server? nil = nicht prüfbar (kein Profil, kein Netz)
    private func opensProfile(_ key: SymmetricKey) async -> Bool? {
        guard let data = try? await api.call("GET", "/api/profile"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let enc = obj["enc"] as? String, enc.hasPrefix(Vault.prefix) else { return nil }
        return Vault.open(enc, key: key) != nil
    }

    /// Entsperren mit Passwort oder Wiederherstellungsschlüssel (z. B. auf einem neuen Gerät)
    func unlockVault(password: String? = nil, recovery: String? = nil, _ context: ModelContext) async throws {
        let box = try await requireVaultBox()
        var key: SymmetricKey?
        if let password { key = Vault.unlock(box, password: password) }
        if let recovery { key = Vault.unlock(box, recovery: recovery) }
        guard let key else {
            throw API.Failure(message: password != nil ? String(localized: "Passwort falsch") : String(localized: "Wiederherstellungsschlüssel falsch"))
        }
        Vault.store(key, for: Vault.id(box))
        Vault.current = Vault.id(box)
        Vault.enabled = true
        vaultLocked = false
        lastRev = 0  // alles noch einmal holen und entschlüsseln
        if pendingProfile == nil { pendingProfile = try? await api.call("GET", "/api/profile") }
        if !profileDirty, let data = pendingProfile, let p = decodeProfile(data) { applyServerProfile(p) }
        pendingProfile = nil
        await sync(context)
    }

    /// Verschlüsselung einschalten: neuer Schlüssel, alles einmal verschlüsselt neu hochladen. Gibt den Wiederherstellungsschlüssel zurück.
    func enableVault(password: String?, _ context: ModelContext) async throws -> String {
        let (box, key, recovery) = Vault.create(password: password)
        let id = Vault.id(box)
        // Erst lokal sichern, dann zum Server: Bricht die App dazwischen ab, liegt dort kein Tresor, dessen Schlüssel
        // und Wiederherstellungsschlüssel niemand hat. Automatisch eingerichtet (ohne Passwort) gehört der
        // Wiederherstellungsschlüssel dazu – er wird sonst nirgends angezeigt.
        Vault.store(key, for: id)
        if password == nil { Keychain.set("vaultRecovery", recovery) }
        do {
            if !demo && !localOnly { _ = try await api.call("PUT", "/api/vault", json: try JSONSerialization.jsonObject(with: JSONEncoder().encode(box))) }
        } catch {
            // Vom Server abgelehnt (z. B. 409: dort liegt schon ein Tresor): Der frische Schlüssel wurde nie benutzt. Bei einem
            // Netzfehler bleibt er liegen – die Anfrage kann trotzdem angekommen sein, das klärt der nächste Abgleich.
            if error is API.Failure {
                Vault.store(nil, for: id)
                if password == nil { Keychain.set("vaultRecovery", pendingRecovery) }
            }
            throw error
        }
        Vault.current = id
        Vault.enabled = true
        vaultLocked = false
        if password == nil { pendingRecovery = recovery }
        reupload(context)
        return recovery
    }

    /// Neues Passwort (das alte wird nicht gebraucht – dieses Gerät hat den Schlüssel)
    func changeVaultPassword(_ password: String) async throws {
        guard let key = Vault.key else { return }
        let box = Vault.rewrap(try await requireVaultBox(), key: key, password: password)
        _ = try await api.call("PUT", "/api/vault", json: try JSONSerialization.jsonObject(with: JSONEncoder().encode(box)))
    }

    private func reupload(_ context: ModelContext) {
        for e in context.allEntries() { e.dirty = true }
        profileDirty = true
        defaults.set(true, forKey: "profileDirty")
        changed(context)
    }

    /// Mahlzeit eintragen – die eine Stelle dafür (Formular, Beschreibung, Favorit, Rezept): Was heute gegessen wurde,
    /// geht bei verbundenem Apple Health auch dorthin. Danach changed() aufrufen.
    func addMeal(_ values: [String: Any], day: String = Day.today, _ context: ModelContext) {
        context.insert(Entry(module: "nutrition", date: day, values: values))
        guard healthEnabled, day == Day.today else { return }
        func n(_ key: String) -> Double { (values[key] as? NSNumber)?.doubleValue ?? 0 }
        Health.saveMeal(name: values["name"] as? String ?? "", kcal: n("kcal"), protein: n("protein"), carbs: n("carbs"), fat: n("fat"))
    }

    func delete(_ entry: Entry, _ context: ModelContext) {
        entry.deleted = true
        entry.touch()
        AppLog.add("löschen " + AppLog.describe(entry))
        changed(context)
    }

    // MARK: Apple Health

    func connectHealth() async {
        guard Health.available else { return }
        try? await Health.authorize()
        healthEnabled = true
    }

    /// Holt Aktivität, Schlaf und Gewicht aus Apple Health in den lokalen Speicher.
    /// Zum Server gehen sie nur mit Zustimmung (healthUpload). Was in der App gelöscht wurde, bleibt gelöscht.
    func importHealth(_ context: ModelContext, days: Int = 30) async {
        guard healthEnabled, !demo else { return }
        for (day, values) in await Health.activity(days: days) {
            context.upsert(id: "activity-" + day, module: "activity", date: day, values: values, dirty: healthUpload, revive: false)
        }
        for m in await Health.bodyMeasurements(days: days) {
            context.upsert(id: m.id, module: "body", date: m.date, values: m.values, dirty: healthUpload, revive: false)
        }
        for m in await Health.symptoms(days: days) {
            context.upsert(id: m.id, module: "symptoms", date: m.date, values: m.values, dirty: healthUpload, revive: false)
        }
        for m in await Health.moods(days: days) {
            context.upsert(id: m.id, module: "mood", date: m.date, values: m.values, dirty: healthUpload, revive: false)
        }
        changed(context)
    }

    /// Zustimmung geändert: bei Erteilung bereits gelesene Health-Daten zum Hochladen vormerken.
    func setHealthUpload(_ on: Bool, _ context: ModelContext) {
        healthUpload = on
        guard on else { return }
        for e in context.allEntries() where e.id.hasPrefix("activity-") || e.id.hasPrefix("health-") { e.dirty = true }
        changed(context)
    }

    /// Kopplungslink aus QR-Code oder Kamera-App: koerperkompass://pair?server=…&code=…
    static func parse(_ text: String) -> (server: String, code: String)? {
        guard let c = URLComponents(string: text), c.scheme == "koerperkompass",
              let server = c.queryItems?.first(where: { $0.name == "server" })?.value,
              let code = c.queryItems?.first(where: { $0.name == "code" })?.value else { return nil }
        return (server, code)
    }
}
