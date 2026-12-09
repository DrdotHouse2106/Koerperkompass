import Foundation
import UIKit
import Security

/// Minimaler Client für den eigenen Körperkompass-Server.
struct API {
    let server: String
    var token: String?

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    struct Status: Decodable {
        let name: String
        let version: String
        let ai: Bool
        var tts: Bool? = nil  // Sprachausgabe auf dem Server eingerichtet
        var reelkoch: Bool? = nil  // Rezepte aus Reels (Reelkoch) eingerichtet
        var api: Int? = nil  // Stand der Schnittstelle; fehlt bei älteren Servern (= 1)
    }

    func call(_ method: String = "GET", _ path: String, json: Any? = nil) async throws -> Data {
        try await response(method, path, json: json).0
    }

    /// Wie call, liefert zusätzlich die Antwort (z. B. für Kopfzeilen)
    func response(_ method: String = "GET", _ path: String, json: Any? = nil) async throws -> (Data, HTTPURLResponse?) {
        guard let url = URL(string: server + path) else { throw Failure(message: String(localized: "Ungültige Server-Adresse")) }
        let costly = path.hasPrefix("/api/ai") || path.hasPrefix("/api/recipes")  // Claude-Aufrufe: dauern und kosten
        var req = URLRequest(url: url, timeoutInterval: costly ? 300 : path == "/api/tts" || path.hasPrefix("/api/entries") ? 60 : 15)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let json { req.httpBody = try JSONSerialization.data(withJSONObject: json) }
        let started = Date()
        // Läuft weiter, auch wenn die App kurz in den Hintergrund geht (z. B. Bildschirm aus während der Coach antwortet)
        let bg = await UIApplication.shared.beginBackgroundTask(withName: path)
        defer { Task { @MainActor in UIApplication.shared.endBackgroundTask(bg) } }
        var result: (Data, URLResponse)?
        do {
            // Kurz abgerissene Verbindung (z. B. WLAN ↔ Mobilfunk, Funkloch): bis zu zweimal wiederholen. Nicht bei
            // Claude-Aufrufen: Die Anfrage kann trotzdem angekommen sein, jede Wiederholung würde noch einmal berechnet.
            let tries = costly ? 1 : 3
            for attempt in 0..<tries where result == nil {
                do { result = try await URLSession.shared.data(for: req) } catch let e as URLError
                    where attempt < tries - 1 && [.networkConnectionLost, .notConnectedToInternet, .cannotConnectToHost].contains(e.code) {
                    AppLog.add("\(method) \(path) → \(e.code == .networkConnectionLost ? "Verbindung unterbrochen" : "kein Netz"), neuer Versuch")
                    try? await Task.sleep(for: .seconds(attempt + 1))
                }
            }
        } catch {
            if path != "/api/log" { AppLog.add("\(method) \(path) → Netzfehler: \(error.localizedDescription)") }
            throw error
        }
        guard let result else { throw URLError(.networkConnectionLost) }
        let (data, resp) = result
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if path != "/api/log" {
            AppLog.add("\(method) \(path.prefix(60)) → \(code) (\(Int(Date().timeIntervalSince(started) * 1000)) ms, \(req.httpBody?.count ?? 0) B)"
                       + ((200..<300).contains(code) ? "" : ": " + String(decoding: data.prefix(300), as: UTF8.self)))
        }
        guard (200..<300).contains(code) else {
            let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw Failure(message: text.isEmpty ? "HTTP \(code)" : text)
        }
        return (data, resp as? HTTPURLResponse)
    }

    func object(_ method: String = "GET", _ path: String, json: Any? = nil) async throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: try await call(method, path, json: json)) as? [String: Any] ?? [:]
    }

    func status() async throws -> Status {
        let s = try JSONDecoder().decode(Status.self, from: try await call("GET", "/api/status"))
        guard s.name == "koerperkompass" else { throw Failure(message: String(localized: "Unter dieser Adresse läuft kein Körperkompass-Server")) }
        return s
    }

    /// „kompass.example.de“ → „https://kompass.example.de“, ohne Schrägstrich am Ende
    static func normalize(_ s: String) -> String {
        var s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.contains("://") { s = "https://" + s }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }
}

/// Das Token liegt im Schlüsselbund, nicht in den UserDefaults.
enum Keychain {
    /// Findet Einträge mit und ohne iCloud-Abgleich
    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key, kSecAttrSynchronizable as String: kSecAttrSynchronizableAny]
    }

    static func get(_ key: String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    /// sync: über den iCloud-Schlüsselbund auf die eigenen Geräte übertragen (von Apple Ende-zu-Ende-verschlüsselt)
    static func set(_ key: String, _ value: String?, sync: Bool = false) {
        SecItemDelete(query(key) as CFDictionary)
        guard let value else { return }
        var q = query(key)
        q[kSecAttrSynchronizable as String] = sync
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(q as CFDictionary, nil)
    }
}
