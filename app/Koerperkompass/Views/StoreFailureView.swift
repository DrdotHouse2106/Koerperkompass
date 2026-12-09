import SwiftData
import SwiftUI

/// Der Datenspeicher auf dem iPhone ließ sich nicht öffnen (z. B. beschädigte Datei, voller Speicher, misslungene
/// Umstellung nach einem Update). Statt abzustürzen erklärt die App, was los ist, und bietet Auswege an: die Datei
/// sichern und – als letzter Schritt – beiseitelegen, damit die App mit einem frischen Speicher wieder startet.
struct StoreFailureView: View {
    @Environment(AppState.self) private var state
    let error: String
    @State private var confirm = false
    @State private var moved = false

    /// Die Dateien des Datenspeichers (SQLite samt Begleitdateien), soweit vorhanden
    private var files: [URL] {
        let base = ModelConfiguration().url
        return [base, URL(fileURLWithPath: base.path + "-wal"), URL(fileURLWithPath: base.path + "-shm")]
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Liegen die Daten auch auf dem Server? Dann kommen sie nach dem Zurücksetzen von dort zurück.
    private var onServer: Bool { state.token != nil && !state.demo && !state.localOnly }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Deine Daten konnten auf diesem iPhone nicht geöffnet werden.", systemImage: "exclamationmark.triangle.fill")
                        .font(.headline).foregroundStyle(.orange)
                    Text("Es wurde nichts gelöscht: Die Datei mit deinen Einträgen liegt weiter auf dem iPhone. Oft hilft es, Speicherplatz freizugeben und die App ganz zu schließen und neu zu öffnen.")
                    Text(onServer
                         ? LocalizedStringKey("Deine Daten liegen außerdem auf deinem Server und werden von dort neu geladen, wenn du den Speicher zurücksetzt.")
                         : "Deine Daten liegen nur auf diesem iPhone. Sichere die Datei, bevor du etwas zurücksetzt.")
                }
                if !files.isEmpty {
                    Section {
                        ForEach(files, id: \.self) { ShareLink($0.lastPathComponent, item: $0) }
                    } header: { Text("Datei sichern") } footer: {
                        Text("Teile alle aufgeführten Dateien, z. B. in „Dateien“ sichern. Daraus lassen sich die Einträge wiederherstellen.")
                    }
                }
                Section {
                    if moved {
                        Label("Erledigt. Schließe die App jetzt ganz (im App-Umschalter nach oben wischen) und öffne sie neu.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Datenspeicher zurücksetzen", role: .destructive) { confirm = true }
                    }
                } footer: {
                    Text("Fehler: \(error)").font(.caption2)
                }
            }
            .themed()
            .navigationTitle("Datenspeicher")
            .confirmationDialog("Datenspeicher zurücksetzen?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Zurücksetzen", role: .destructive) { moveAside() }
            } message: {
                Text(onServer
                     ? LocalizedStringKey("Die beschädigte Datei wird beiseitegelegt, die App startet mit einem leeren Speicher und lädt deine Daten neu vom Server. Änderungen, die noch nicht übertragen waren, fehlen danach.")
                     : "Die beschädigte Datei wird beiseitegelegt und die App startet leer. Deine bisherigen Einträge sind dann in der App nicht mehr sichtbar – sichere vorher die Datei.")
            }
        }
    }

    /// Datei nicht löschen, nur umbenennen – und den Abgleich wieder von vorn beginnen lassen
    private func moveAside() {
        let stamp = Int(Date().timeIntervalSince1970)
        for f in files {
            try? FileManager.default.moveItem(at: f, to: f.deletingLastPathComponent().appendingPathComponent("defekt-\(stamp)-" + f.lastPathComponent))
        }
        UserDefaults.standard.set(0, forKey: "lastRev")
        moved = true
    }
}
