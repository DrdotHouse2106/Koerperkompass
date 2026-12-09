import SwiftData
import SwiftUI

@main
struct KoerperkompassApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .preferredColorScheme(.dark)
                .tint(Theme.orange)
        }
        .modelContainer(sharedContainer)
    }
}

/// Erster Start → Verbinden, danach Einrichtung, danach die App.
struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let storeError {
                StoreFailureView(error: storeError)
            } else if !state.isConnected {
                ConnectView()
            } else if state.vaultLocked {
                VaultUnlockView()
            } else if !state.profile.isSetUp {
                NavigationStack { SetupView() }
            } else {
                MainView()
                    // Verschlüsselung wurde automatisch eingerichtet: Wiederherstellungsschlüssel einmal sichern lassen
                    .sheet(isPresented: .constant(state.pendingRecovery != nil)) {
                        NavigationStack { VaultView() }.interactiveDismissDisabled()
                    }
            }
        }
        .onOpenURL { state.pendingLink = $0 }
        .onChange(of: phase) {
            AppLog.add("App \(phase == .active ? "aktiv" : phase == .background ? "im Hintergrund" : "inaktiv")")
            if phase == .background && storeError == nil {
                state.flushSync(context)  // noch wartende Änderungen jetzt übertragen
                Task { await AppLog.flush(state.api) }
            }
            // Ohne lesbaren Datenspeicher nichts abgleichen: Der Stand (lastRev) liefe sonst der Datei davon
            if phase == .active && storeError == nil {
                Task.detached(priority: .utility) { Speaker.pruneCache() }  // alte vorgelesene Töne aufräumen
                Task {
                    await state.importHealth(context)
                    await state.sync(context)
                    await refreshMotivation(state, context)  // Sprüche für die nächsten 14 Tage auffüllen
                    await Reminders.refresh()  // Trinkerinnerungen für die nächsten Tage nachfüllen
                    _ = await WeekReport.schedule(state, context)  // Wochenbericht für den nächsten Termin planen
                    RecipePoller.shared.start(state)  // offene Rezept-Aufträge abholen
                }
            }
        }
    }
}

struct MainView: View {
    @Environment(AppState.self) private var state
    @State private var tab = "heute"
    @State private var router = Router.shared
    var body: some View {
        TabView(selection: Binding(get: { tab }, set: { tab = $0; AppLog.add("Tab \($0)") })) {
            DashboardView().tag("heute").tabItem { Label("Heute", systemImage: "square.grid.2x2.fill") }
            TrainingView().tag("training").tabItem { Label("Training", systemImage: "dumbbell.fill") }
            NavigationStack { QuestModule().detail([]).navigationTitle("Abenteuer").themed() }
                .tabItem { Label("Abenteuer", systemImage: "flag.checkered") }.tag("abenteuer")
            CoachView().tag("coach").tabItem { Label("Coach", systemImage: "bubble.left.and.text.bubble.right.fill") }
            SettingsView().tag("einstellungen").tabItem { Label("Einstellungen", systemImage: "gearshape.fill") }
        }
        // Link von der Claude-Anmeldeseite (koerperkompass://claude-connect?req=CODE): Freigabe bestätigen
        .sheet(isPresented: Binding(get: { state.pendingLink?.host == "claude-connect" }, set: { if !$0 { state.pendingLink = nil } })) {
            let code = state.pendingLink.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "req" }?.value } ?? ""
            NavigationStack { ClaudeConnectView(code: code).toolbar { Button("Fertig") { state.pendingLink = nil } } }
        }
        // Aus einer Mitteilung: Coach-Tab bzw. „Heute“ (dort öffnet die Übersicht Getränke, Motivation oder Wochenbericht)
        .onChange(of: router.route, initial: true) {
            guard let r = router.route else { return }
            if r == "coach" { tab = "coach"; router.route = nil } else { tab = "heute" }
        }
    }
}

/// Übersicht: Begrüßung, Schnell-Buttons für Getränke und eine Kachel pro aktivem Modul
struct DashboardView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date) private var entries: [Entry]
    @State private var router = Router.shared
    @State private var open: String?  // aus einer Mitteilung geöffnet: „water“, „motivation“ oder „week“ (Wochenbericht)

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let base = h < 11 ? String(localized: "Guten Morgen") : h < 18 ? String(localized: "Hallo") : String(localized: "Guten Abend")
        return state.profile.name.map { "\(base), \($0)" } ?? base
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Date(), format: .dateTime.weekday(.wide).day().month(.wide)).font(.subheadline).foregroundStyle(.secondary)
                    Text(greeting).font(.largeTitle.bold())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                NavigationLink { MotivationView() } label: {
                    Label("Motivation – Sprüche ohne Ende", systemImage: "sparkles")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(LinearGradient(colors: [Theme.petrol.opacity(0.5), Theme.orange.opacity(0.4)], startPoint: .leading, endPoint: .trailing),
                                    in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .padding(.horizontal)
                if state.profile.modules.contains("water") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Schnell eintragen").font(.caption.bold()).foregroundStyle(.secondary)
                        QuickDrinks()
                    }
                    .padding(.horizontal)
                }
                if state.demo {
                    Label("Demo-Modus mit Beispieldaten", systemImage: "play.circle")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let error = state.syncError {
                    Label("Offline – Änderungen werden später übertragen (\(error))", systemImage: "wifi.slash")
                        .font(.footnote).foregroundStyle(.orange).padding(.horizontal)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                    ForEach(state.activeModules, id: \.id) { m in
                        // Ernährung bekommt zusätzlich Getränke mit Kalorien (Bier, Saft …)
                        let list = entries.filter {
                            !$0.deleted && ($0.module == m.id || (m.id == "nutrition" && $0.module == "water" && ($0.num("kcal") ?? 0) > 0))
                        }
                        NavigationLink {
                            m.detail(list).navigationTitle(Text(m.name)).themed()
                        } label: {
                            m.tile(list)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $open) { target in
                if target == "motivation" {
                    MotivationView()
                } else if target == "week" {
                    WeekReportView()
                } else {
                    WaterModule().detail(entries.filter { $0.module == "water" && !$0.deleted }).navigationTitle(Text(WaterModule().name)).themed()
                }
            }
            .onChange(of: router.route, initial: true) {
                if let r = router.route, r == "water" || r == "motivation" || r == "week" { open = r; router.route = nil }
            }
            .refreshable {
                await state.importHealth(context)
                await state.sync(context)
            }
        }
    }
}
