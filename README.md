# 🧭 Körperkompass

**Ernährung, Gewicht, Aktivität und Schlaf an einem Ort – deine Daten auf deinem eigenen Server.**

Körperkompass besteht aus zwei Teilen:

- **iOS-App** (`app/`) – eine App für alle im App Store. SwiftUI, iOS 17+, keine externen Abhängigkeiten.
- **Server** (`server/`) – den **jeder Nutzer selbst betreibt**: eine Go-Binary mit SQLite, als Docker-Image verfügbar.

Es gibt keinen zentralen Dienst: Die Entwickler betreiben keinen Server und sehen keine Daten. Jeder ist für seine eigenen Gesundheitsdaten verantwortlich.

[English version](README.en.md) · [Datenschutz / Privacy](PRIVACY.md)

> ⚠️ **Alle Werte (Kalorienbedarf, Nährwert-Schätzungen, Auswertungen) sind nur Schätzungen und ersetzen keine ärztliche oder ernährungsfachliche Beratung.**

---

## Was die App kann

| | |
|---|---|
| 🍽 **Ernährung** | Tagesziele, Ringe für Eiweiß/Kohlenhydrate/Fett, 7-Tage-Diagramm, Tagebuch (Frühstück, Mittag, Abend, Snack). **Frei beschreiben oder sprechen** („Zum Frühstück 2 Berliner“) – Claude Haiku bzw. Apple Intelligence schätzt die Nährwerte, du prüfst vor dem Speichern; häufige Lebensmittel mit einem Tipp; **Foto** vom Teller oder der Packung (Nährwerttabelle wird abgelesen, z. B. „halbe Packung“) |
| ⚖️ **Gewicht & Maße** | Gewicht, Körperfett, Taille, Hüfte, Brust – mit Verlauf und Wunschgewicht |
| 🚶 **Aktivität & Schlaf** | Schritte, aktive Energie, Schlaf, Ruhepuls und Trainings aus Apple Health |
| 🗺 **Mein Plan** | Überblick: Gewichtsverlauf bis zum Ziel, BMI-Skala, Tagesziele, Wasser und Training |
| 🏁 **Abenteuer** | Gamification: Charakterkarte (Level, Workouts, Serie, Klasse, Rang), teilbare Spielerkarte mit eigenem Foto, Erfolge, Wochenleiste und 🔥-Serie, tägliche Quests, eigene Quests (z. B. Lesen, Meditieren), XP, Level, Ränge (Wanderer → Legende), Attribute (Kraft, Ausdauer, Erholung, Disziplin, Balance) |
| 🧠 **Stimmung** | Seelisches Wohlbefinden wie in Apple Health: Stimmung von sehr unangenehm bis sehr angenehm, Gefühle und Lebensbereiche, Verlauf; liest und schreibt den „Gemütszustand“ in Apple Health (iOS 18); Kompass zeigt Zusammenhänge mit Schlaf und Schritten |
| 😴 **Schlaf** | Wie gut du geschlafen hast (5 Stufen), Dauer (aus Apple Health vorbelegt) und was gestört hat; der Coach schlägt den Eintrag vor, wenn du davon erzählst, und passt Training und Tag an |
| 🤒 **Beschwerden** | Krankheitssymptome und Beschwerden (verstopfte Nase, Husten, Kopfschmerzen, Fieber …) mit Stärke wie in Apple Health „Symptome“ (lesen und schreiben); der Coach schlägt Einträge vor, wenn du sie erwähnst, und passt Trainingsempfehlungen an |
| 📚 **Übungsbibliothek** | Rund 870 Übungen ([free-exercise-db](https://github.com/yuhonas/free-exercise-db), gemeinfrei): Filter nach Muskelgruppe und eigenen Geräten, Körperfigur mit Haupt- (rot) und Hilfsmuskeln (blau), Bilder im Wechsel, Anleitung (von Claude einmalig übersetzt), YouTube-Suche, eigene Rekorde und Stufen |
| 📈 **Übungen** | Sätze mit Wiederholungen und Gewicht, Verlauf pro Übung, Stufen Bronze → Silber → Gold → Platin |
| 🏋️ **Trainingsprogramme** | 4-Wochen-Programme mit Trainings- und Ruhetagen, XP pro Einheit, Vorlagen oder persönlich von Claude erstellt; optional Strafpunkte für verpasste Einheiten |
| 📖 **Rezepte** | Eigene Rezeptsammlung: **Link einfügen** – erkannt wird automatisch: Reel oder Video (Facebook, Instagram, TikTok, YouTube) geht an Reelkoch auf deinem Server, Rezeptseiten (z. B. Chefkoch) werden direkt übernommen – oder Rezepttext bzw. Foto (Kochbuchseite, Screenshot) einfügen, eigenes Foto zum Rezept, Export als PDF oder Text. Aus Facebook, Instagram & Co. direkt über Teilen: Kurzbefehl mit der Aktion „Rezept aus Link speichern“ und „Im Teilen-Menü anzeigen“. Nährwerte pro Portion, „Gegessen“ trägt Portionen in die Ernährung ein, der Coach schlägt passende Rezepte vor. **Mit dem Coach kochen:** Schritt-für-Schritt-Hilfe zum Rezept mit Rückfragen per Text oder Sprache, „Freihändig“ hört nach jeder Antwort wieder zu |
| 💧 **Getränke** | Wasser, Kaffee, Tee, Bier, Wein, Softdrinks … mit einem Tipp; Trinkziel, Koffein, Alkohol, Kalorien zählen in die Ernährung; **Trinkerinnerung**, direkt in der Mitteilung abhakbar |
| 🏋️ **Training** | eigener Tab: heutige Einheit, Empfehlungen passend zu Ziel und Aktivität, neun fertige Programme. **Rückmeldung nach jeder Einheit** (zu leicht / genau richtig / zu schwer) passt die nächste Einheit an – mit Claude konkret auf Basis von Verlauf und eingetragenen Sätzen |
| 🔔 **Erinnerungen** | Motivierende Sprüche morgens (und optional abends) – jeden Tag ein anderer, persönlich mit Name, Serie und Ziel; Trinkerinnerung mit wechselnden Texten; tägliche Coach-Erinnerung |
| ✨ **Motivation** | Stile: **Sanft**, **Dark**. **Dark** (ernste Kurzgeschichten über Disziplin, Deutsch/Englisch/gemischt, rote Schlagworte auf Schwarz-Weiß, Zeile für Zeile mit tiefer Stimme vorgelesen). **Dauer-Coach:** 10–30 Minuten ununterbrochener Monolog im Dark-Stil über einem Klangteppich, persönlich zu deinem Weg, läuft auch bei gesperrtem Bildschirm. Sprüche ohne Ende zum Durchwischen (Vorrat plus persönliche Sprüche zu deinen Daten), Favoriten, Teilen, als Bild sichern. Kurzbefehl „Motivations-Hintergrundbild“ – mit einer Automation und „Hintergrundbild festlegen“ jeden Tag ein neuer Spruch als Hintergrund |
| 🎙 **Trainings-Coach (Sprache)** | Im Training sprechen („10 Wiederholungen mit 60 Kilo, war schwer“): Satz wird eingetragen, Antwort vorgelesen, Pause runtergezählt, „Feuer mich an!“ – Stil wählbar: 🎖 Drill Sergeant, 💀 Drill Sergeant – Hardcore (derb, nur nach Rückfrage), ☠️ Drill Sergeant – Ohne Gnade (greift persönlich an, nur nach eigener Rückfrage), 🤜 Kumpel, 📣 Cheerleader, 🧘 Ruhig & sachlich. Mit Apple Intelligence auf dem iPhone, kostenlos und offline. Dazu Siri: „Wasser in Körperkompass eintragen“ |
| 💬 **Gesundheitscoach** | Persönlicher Coach (Claude) im Chat **oder per Sprache** (Mikrofon, Antworten werden vorgelesen): kennt Profil, Ziele, Essen, Getränke, Gewicht und Training, gibt ein Tagesbriefing und konkrete nächste Schritte. **Gesprächsmodus:** freihändig reden – sprechen, kurz Pause, der Coach antwortet mit Stimme und hört danach wieder zu. Erzählst du ihm, was du gegessen, getrunken oder gewogen hast, schlägt er die Einträge vor – ein Tipp trägt sie ein. Tägliche Erinnerung, Verlauf bleibt auf dem iPhone. Braucht `ANTHROPIC_API_KEY` |
| 🧭 **Kompass** | Auswertung über 7/30/90 Tage: Durchschnitte, Trends, Zielerreichung, Zusammenhänge (z. B. Schlaf ↔ Kalorien). Optional ausführliche Auswertung mit Claude |
| 📅 **Wochenbericht** | Einmal pro Woche eine Mitteilung mit den wichtigsten Zahlen (Wochentag und Uhrzeit wählbar), dazu eine Seite unter Kompass: die letzten 7 Tage gegen die 7 Tage davor und eine Empfehlung. Wird nur auf dem iPhone berechnet – ohne Server und ohne KI |
| 🤝 **Freunde (dezentral)** | Freundschaften mit Nutzern auf deinem oder **anderen Körperkompass-Servern** – ohne zentralen Dienst. Freundesliste mit Spielerkarten, Wochen-Challenge mit Bestenliste, optional Freunde von Freunden. Geteilt werden nur Spielwerte, nie Gesundheitsdaten |
| 🔐 **Ende-zu-Ende-Verschlüsselung** | Immer an: Einträge und Profil werden auf dem iPhone verschlüsselt, der Server (und sein Betreiber) sieht keine Inhalte. Der Schlüssel liegt im iCloud-Schlüsselbund und ist auf deinen Geräten mit derselben Apple-ID von selbst da; dazu ein Wiederherstellungsschlüssel und auf Wunsch ein eigenes Passwort |
| 📱 **Nur auf dem iPhone** | Auf Wunsch bleiben alle Daten nur auf dem iPhone: Der Server löscht seine Kopie und leitet nur noch an Claude und die Sprachausgabe weiter (Einstellungen → Speicherort) |
| 👥 **Mehrere Nutzer** | weitere Personen einladen – jede mit eigenem Konto, eigenen Zugängen und eigenen Daten |
| ✈️ **Offline** | lokaler Zwischenspeicher, Abgleich sobald der Server erreichbar ist |
| 🎮 **Demo-Modus** | mit Beispieldaten, ganz ohne Server |

Sprachen: Deutsch (Standard) und Englisch.

### Screenshots

| Heute | Ernährung | Kompass | Einstellungen |
|---|---|---|---|
| _Platzhalter_ | _Platzhalter_ | _Platzhalter_ | _Platzhalter_ |

<!-- Screenshots unter docs/screenshots/ ablegen und hier einbinden, z. B. ![Heute](docs/screenshots/heute.png) -->

---

## Server einrichten

### Mit Docker Compose

```bash
mkdir koerperkompass && cd koerperkompass
curl -O https://raw.githubusercontent.com/DrdotHouse2106/Koerperkompass/main/server/docker-compose.yml
docker compose up -d
docker compose logs        # zeigt den Kopplungscode
```

Danach `http://<server-ip>:8080` im Browser öffnen: Dort steht der Kopplungscode auch als QR-Code.

**Umgebungsvariablen** (alle optional):

| Variable | Bedeutung |
|---|---|
| `ANTHROPIC_API_KEY` | eigener Claude-API-Key ([console.anthropic.com](https://console.anthropic.com)) für Foto-Erkennung und ausführliche Analyse. Ohne Key gibt es nur die lokale Auswertung. |
| `KK_PUBLIC_URL` | öffentliche Adresse, z. B. `https://kompass.example.de` (für den QR-Code hinter einem Reverse Proxy) |
| `KK_MODEL` | Claude-Modell für Coach, Fotos, Analyse und Training (Standard: `claude-opus-5-5`; günstiger: `claude-sonnet-5-5` oder `claude-haiku-5-5`) |
| `KK_AI_DAILY_LIMIT` | Kostenbremse: höchstens so viele Claude-Aufrufe je Nutzer und Tag (Standard `200`, `0` = unbegrenzt). Darüber antwortet der Server mit 429 „Tagesgrenze für KI-Anfragen erreicht“ |
| `KK_MODEL_SMALL` | kleines Modell für die täglichen Motivationssprüche (Standard: `claude-haiku-5-5`) |
| `KK_TTS_WAKE_MAC`, `KK_TTS_WAKE_ADDR` | Sprach-PC per Wake-on-LAN wecken, wenn ein Coach startet (MAC-Adresse und Broadcast-Ziel, z. B. `192.168.x.255:9`) |
| `KK_REELKOCH_URL`, `KK_REELKOCH_TOKEN`, `KK_REELKOCH_HOSTS` | optional: Adresse und API-Token von [Reelkoch](https://github.com/DrdotHouse2106/Reelkoch) (Token unter Reelkoch → Konto) – Rezepte aus Reels/Videos; welche Links als Video gelten (Standard: Facebook, Instagram, TikTok, YouTube – für YouTube in Reelkoch `ERLAUBTE_HOSTS` ergänzen) |
| `KK_TTS_URL`, `KK_TTS_DIR`, `KK_TTS_VOICES` | Sprachdienste (Piper/Kartoffelbox, durch Komma getrennt, der Reihe nach), Ordner für vorab gerenderte und zwischengespeicherte Sätze, Stimme je Coach-Stil (siehe `tools/tts/LIESMICH.md`) |
| `KK_TTS_CACHE_DAYS`, `KK_TTS_CACHE_MB` | Zwischenspeicher für live gesprochene Antworten (Unterordner `cache` im Tonordner): Dateien werden nach so vielen Tagen gelöscht (Standard `14`, `0` = gar nicht speichern) und der Ordner bleibt unter dieser Größe (Standard `300` MB, das Älteste geht zuerst). Vorab gerenderte Sätze bleiben unberührt |
| `KK_BACKUP_KEEP` | so viele nächtliche Sicherungen der Datenbank bleiben im Ordner `backup` neben der Datenbank (Standard `7`, `0` = keine Sicherung) |
| `KK_ACCESS_LOG` | `off` schreibt nur noch Serverfehler ins Protokoll. Sonst je Anfrage eine Zeile mit Route, Status und Dauer – ohne Inhalte, Tokens, Kennungen oder IP-Adressen |
| `KK_CLAUDE_REDIRECTS` | zusätzliche erlaubte Rücksprung-Adressen für den Claude-Connector (durch Komma getrennt, ganze Adresse); Standard: nur Claude (`claude.ai`, `claude.com`) |
| `KK_TELEMETRY` | `off` schaltet das Weiterleiten anonymer Verbesserungsdaten an die Entwickler ab (nur relevant, wenn Nutzer es in der App freiwillig einschalten) |
| `KK_TELEMETRY_URL` | Ziel für anonyme Verbesserungsdaten (Standard: Hauptserver des Projekts) |
| `KK_COLLECT`, `KK_COLLECT_TOKEN` | nur für den Hauptserver: `KK_COLLECT=1` nimmt anonyme Daten an, Abruf mit `GET /api/collect` und `Authorization: Bearer <KK_COLLECT_TOKEN>` |
| `KK_TRUSTED_PROXY`, `KK_COLLECT_LIMIT` | Hauptserver: IP des eigenen Reverse Proxys (dann zählt dessen `X-Forwarded-For`) und Anfragen pro Absender-IP und Stunde für `/api/collect` (Standard 30). Zusätzlich: höchstens 1 MB pro Anfrage, nur bekannte Felder |
| `PORT` | Port (Standard: `8080`) |
| `KK_DB` | Pfad der SQLite-Datei (im Image: `/data/koerperkompass.db`) |

Anfragen an Claude nutzen den serverseitigen Fallback der API: Lehnt das Modell eine Anfrage ab, beantwortet ein Ersatzmodell sie.

### Apple Intelligence und Claude – wer macht was?

| Funktion | Läuft mit | Kosten |
|---|---|---|
| Sprach-Coach im Training, „Einheit für mich anpassen“, tägliche persönliche Sprüche | 🍏 Apple Intelligence **auf dem iPhone** (iOS 26, iPhone 15 Pro oder neuer) – offline, Daten verlassen das Gerät nicht | 0 € |
| Siri: „Wasser in Körperkompass eintragen“ | 🍏 Kurzbefehle | 0 € |
| Coach-Chat, Auswertungen, neue Trainingsprogramme, Foto-Nährwerte | ☁️ Claude über deinen Server (`ANTHROPIC_API_KEY`) | siehe unten |

Ohne Apple Intelligence (ältere iPhones) übernimmt **Claude Haiku** (`KK_MODEL_SMALL`) alles rund ums Training – Trainings-Coach,
Einheit anpassen, Sprüche – für Bruchteile eines Cents pro Antwort. Ohne Claude-Key erkennt der Trainings-Coach nur Wiederholungen und Gewicht.

### Natürliche Stimmen vom eigenen Server (optional)

Statt der iPhone-Stimme kann dein Server die Coaches sprechen lassen – mit **Piper** (schnell, jede CPU) und/oder
**Kartoffelbox** (sehr natürlich, Grafikkarte empfohlen), je Coach-Stil mit eigenem Tonfall. Feste Sprüche lassen sich vorab
rendern. Alles bleibt im Heimnetz, keine laufenden Kosten. Anleitung: [tools/tts/LIESMICH.md](tools/tts/LIESMICH.md).

### Was kostet die Claude API?

Abgerechnet wird über dein eigenes Konto bei Anthropic, nach verbrauchten Tokens. Grobe Richtwerte pro Aufruf (Stand November 2026,
inklusive der Denk-Tokens; tatsächliche Kosten schwanken je nach Datenmenge):

| Funktion | Opus 5.5 (Standard) | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| Coach-Nachricht | ca. 3–6 ct | ca. 1,5–3 ct | ca. 0,1 ct |
| Foto-Schätzung | ca. 1–2 ct | ca. 0,5–1 ct | < 0,1 ct |
| Nächste Einheit anpassen / Programm erstellen | ca. 3–10 ct | ca. 1,5–5 ct | ca. 0,2 ct |
| Analyse (Kompass) | ca. 3–6 ct | ca. 1,5–3 ct | ca. 0,1 ct |
| Motivationssprüche (1× täglich, immer Haiku) | – | – | ca. 0,05 ct |

Beispiel: 3 Fotos, 5 Coach-Nachrichten und 1 Trainingsanpassung pro Tag ≈ 30 ct/Tag mit Opus (≈ 9 €/Monat),
≈ 15 ct/Tag mit Sonnet (≈ 4–5 €/Monat), < 1 ct/Tag mit Haiku. Mit `KK_MODEL=claude-sonnet-5-5` halbierst du die Kosten bei
kaum spürbarem Qualitätsunterschied. In der Anthropic Console kannst du ein monatliches Ausgabenlimit setzen.

**Kostenbremse:** Der Server lässt je Nutzer höchstens `KK_AI_DAILY_LIMIT` Claude-Aufrufe pro Tag zu (Standard 200) und
begrenzt die Größe aller Eingaben (zu große Anfragen: 413). Ist die Grenze erreicht, meldet die App „Tagesgrenze für
KI-Anfragen erreicht“ – am nächsten Tag (Serverzeit) geht es weiter. Stand und Grenze stehen unter Einstellungen → KI-Verbrauch
(`GET /api/usage`: `today`, `limit`).

**Zwischenspeicher bei Claude:** Die festen Regeln eines Auftrags (beim Coach rund 2000 Tokens) gehen als eigener Block
mit `cache_control` an Claude, die wechselnden Daten dahinter. Folgt die nächste Anfrage innerhalb von etwa fünf Minuten,
rechnet Anthropic diesen Anfang nur zu einem Bruchteil ab. Der Server zählt diese Tokens getrennt mit
(`GET /api/usage`: `cacheRead`, `cacheWrite`).

### Auf Proxmox (LXC)

**Variante A – Docker im LXC:** Debian-12-Container anlegen (unprivilegiert, Option *Nesting* aktivieren), dann:

```bash
apt update && apt install -y docker.io docker-compose-plugin curl
```

und weiter wie bei Docker Compose.

**Variante B – ohne Docker:** Debian-12-Container anlegen, dann:

```bash
apt update && apt install -y golang git
git clone https://github.com/DrdotHouse2106/Koerperkompass.git /opt/kk-src
cd /opt/kk-src/server
# Wenig RAM (z. B. LXC mit 4 GB, /tmp im RAM): Zwischendateien auf die Platte legen und nur einen Kern nutzen
export GOCACHE=/var/tmp/go-cache GOTMPDIR=/var/tmp GOMAXPROCS=1
CGO_ENABLED=0 go build -p 1 -trimpath -ldflags "-s -w -X main.version=$(git rev-parse --short=7 HEAD)" -o /usr/local/bin/koerperkompass .
# Eigener Benutzer statt root; Daten nur für diesen Benutzer lesbar
useradd --system --home /var/lib/koerperkompass --shell /usr/sbin/nologin koerperkompass
install -d -m 700 -o koerperkompass -g koerperkompass /var/lib/koerperkompass
install -m 600 /dev/null /etc/koerperkompass.env   # Schlüssel hier eintragen, z. B. ANTHROPIC_API_KEY=…
cat > /etc/systemd/system/koerperkompass.service <<'EOF'
[Unit]
Description=Körperkompass-Server
After=network.target

[Service]
User=koerperkompass
Environment=KK_DB=/var/lib/koerperkompass/koerperkompass.db
EnvironmentFile=-/etc/koerperkompass.env
ExecStart=/usr/local/bin/koerperkompass
Restart=always
# Abschottung: nur das Datenverzeichnis ist beschreibbar, neue Dateien nur für den Dienst lesbar
UMask=0077
NoNewPrivileges=yes
ProtectSystem=strict
ReadWritePaths=/var/lib/koerperkompass
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
LockPersonality=yes

[Install]
WantedBy=multi-user.target
EOF
systemctl enable --now koerperkompass
journalctl -u koerperkompass   # Kopplungscode
```

> Braucht der Server eine neuere Go-Version als Debian mitbringt, Go von [go.dev/dl](https://go.dev/dl/) installieren.
>
> **Häufiges Problem – Build bricht ab („killed“/OOM):** Der Compiler braucht für das Claude-SDK etwa 2,5 GB RAM, und im LXC liegt `/tmp`
> oft als tmpfs im Arbeitsspeicher. Deshalb oben `GOCACHE`/`GOTMPDIR` auf die Platte legen und mit `GOMAXPROCS=1` bzw. `-p 1` bauen –
> oder dem Container vorübergehend mehr RAM geben bzw. die Docker-Variante nutzen.
>
> **Update:** `cd /opt/kk-src && git pull`, Build-Befehl wiederholen, `systemctl restart koerperkompass`. Die Datenbank wird beim Start automatisch ergänzt.

### HTTPS über Reverse Proxy

Die App verlangt HTTPS (Ausnahme: `http://` im lokalen Netz zum Testen). Den Server **nicht ungeschützt** ins Internet stellen, sondern hinter einen Reverse Proxy mit Zertifikat.

**Caddy** (`Caddyfile`, Zertifikat kommt automatisch):

```
kompass.example.de {
    reverse_proxy 192.168.1.20:8080
}
```

**Nginx Proxy Manager:**

1. *Hosts → Proxy Hosts → Add Proxy Host*
2. Domain: `kompass.example.de`, Scheme `http`, Forward Hostname/IP: IP des Servers, Port `8080`
3. Tab *SSL*: „Request a new SSL Certificate“, *Force SSL* und *HTTP/2* aktivieren
4. Tab *Advanced* (für Fotos und längere Claude-Antworten):
   ```
   client_max_body_size 20m;
   proxy_read_timeout 300s;
   proxy_send_timeout 300s;
   ```

> **Andere nginx-Proxys (z. B. Plesk):** dieselben drei Zeilen in die zusätzlichen nginx-Anweisungen. Ohne sie bricht nginx
> Anfragen nach 60 s ab (Fehler 504) – etwa ausführliche Auswertungen, Trainingspläne oder Rezepte mit mehreren Varianten.

Danach `KK_PUBLIC_URL=https://kompass.example.de` setzen, damit der QR-Code die richtige Adresse enthält.

Alternativ ohne offenen Port: VPN (WireGuard, Tailscale) und die Adresse im VPN verwenden.

### Backup

Alle Daten liegen in **einer SQLite-Datei** (`data/koerperkompass.db`, dazu ggf. `-wal`/`-shm`).

- **Eingebaut:** Der Server legt jede Nacht gegen 3 Uhr (und beim Start, falls heute noch keine da ist) eine vollständige
  Kopie unter `data/backup/koerperkompass-JJJJ-MM-TT.db` ab und behält die neuesten 7 (`KK_BACKUP_KEEP`). Das schützt
  vor einer beschädigten Datei oder einem Fehlgriff – **nicht** vor dem Ausfall der Platte: Kopiere den Ordner
  `data/backup/` regelmäßig auf ein anderes Gerät.
- **Von Hand:** Container kurz stoppen und den Ordner `data/` kopieren:
  `docker compose stop && cp -a data backup-$(date +%F) && docker compose start`
- **Im laufenden Betrieb:** `sqlite3 data/koerperkompass.db ".backup backup.db"`
- **Zurückspielen:** Container stoppen, die gewünschte Sicherung als `data/koerperkompass.db` ablegen (vorhandene
  `-wal`/`-shm`-Dateien löschen), Container starten.

Einträge und Profil sind in jeder Sicherung **Ende-zu-Ende-verschlüsselt** – lesbar nur mit dem Schlüssel aus der App
(iCloud-Schlüsselbund, Wiederherstellungsschlüssel oder Passwort). Das gilt auch für `GET /api/export`: Es liefert die
verschlüsselten Einträge eines Nutzers. Eine **lesbare** Kopie gibt es nur in der App unter *Einstellungen → Daten → Export*.

---

## Claude-Connector (mit dem eigenen Claude-Abo)

Körperkompass lässt sich in der Claude-App bzw. auf claude.ai als **benutzerdefinierter Connector** einbinden. Dann
sprichst du dort – über dein eigenes Claude-Abo – mit deinen Daten und lässt Claude Essen, Getränke, Gewicht, Stimmung
oder Beschwerden eintragen.

1. App: Einstellungen → Claude API → **Claude-Connector**, Adresse kopieren (`<KK_PUBLIC_URL>/mcp`).
2. Claude: Einstellungen → Connectors → Benutzerdefinierten Connector hinzufügen → „Verbinden“.
3. Auf der Anmeldeseite „In Körperkompass öffnen“ tippen (oder den Code in der App eingeben). Die App zeigt, wer anfragt
   und wohin der Zugang geht (z. B. `claude.ai`); dann freigeben. Nur freigeben, was du gerade selbst gestartet hast.

**Sicherheit:** Der Server gibt Anmeldecodes nur an die Rücksprung-Adressen von Claude heraus
(`https://claude.ai/api/mcp/auth_callback` und `https://claude.com/api/mcp/auth_callback`); andere Clients werden schon bei
der Registrierung abgelehnt (steht dann im Server-Protokoll). Weitere Adressen trägst du mit
`KK_CLAUDE_REDIRECTS` ein (durch Komma getrennt, jeweils die ganze Adresse). Für **Claude Code** (meldet sich über den eigenen
Rechner mit wechselndem Port an): `KK_CLAUDE_REDIRECTS=http://localhost/callback,http://127.0.0.1/callback` – ein Eintrag
für `localhost` bzw. `127.0.0.1` ohne Port gilt für jeden Port. Das ist bewusst nicht voreingestellt: An eine solche Adresse
kann jedes Programm auf dem Rechner dessen gelangen, der die Anmeldung startet.
Das Zugangstoken gilt ein Jahr; danach in Claude neu verbinden. Eine neue Verbindung ersetzt die alte. „Daten an Claude
senden“ schaltet die Freigabe nicht von selbst ein – ohne diese Zustimmung gibt die App nichts frei, und wer sie später
ausschaltet, leert beim nächsten Abgleich die Kurzfassung auf dem Server.

**Verschlüsselung:** Die App erzeugt einen Freigabe-Schlüssel und lädt damit verschlüsselt eine Kurzfassung hoch
(heute, letzte 7 Tage, Ziele – bei jedem Abgleich neu). Der Schlüssel steckt nur im Zugangstoken, das Claude bekommt;
der Server speichert davon nur einen Prüfwert. Nur während einer Anfrage von Claude entschlüsselt der Server die
Kurzfassung im Arbeitsspeicher. Einträge von Claude liegen ebenfalls verschlüsselt im Eingangskorb, bis die App sie
übernimmt. Voraussetzung: `KK_PUBLIC_URL` ist gesetzt und der Server ist per HTTPS erreichbar (auch `/mcp`, `/oauth/…`
und `/.well-known/oauth-…`).

## KI-Relais (zentraler KI-Dienst)

Wer keinen eigenen Claude-Schlüssel hat, kann die KI über ein zentrales Relais nutzen. Das Relais ist dieselbe Binary
in einer zweiten Rolle: Es prüft einen Relais-Schlüssel mit Guthaben, leitet die Anfrage mit dem Claude-Schlüssel des
Relais-Betreibers an Anthropic weiter, zählt die Tokens aus der Antwort und bucht die Kosten ab. **Inhalte werden weder
gespeichert noch protokolliert.** Erlaubt sind nur Anfragen, wie sie der Körperkompass-Server stellt (ohne Streaming,
erlaubte Modelle, `max_tokens` ≤ 16000).

**Körperkompass-Server ans Relais anschließen** – statt eines eigenen Claude-Schlüssels:

```bash
ANTHROPIC_BASE_URL=https://ki.example.org
ANTHROPIC_API_KEY=kkr_…            # Relais-Schlüssel
```

**Relais betreiben:**

```bash
ANTHROPIC_API_KEY=sk-ant-…  RELAY_DB=/var/lib/kk-relay/relay.db  koerperkompass relay
koerperkompass relay-key add <Name> 10      # neuer Schlüssel mit 10 € Guthaben (wird nur einmal angezeigt)
koerperkompass relay-key topup <Name> 10    # aufladen
koerperkompass relay-key list               # Guthaben und Verbrauch
```

| Variable | Bedeutung |
|---|---|
| `RELAY_ADDR` | Adresse, Standard `:8090` (hinter einen Reverse Proxy mit HTTPS stellen) |
| `RELAY_DB` | SQLite-Datei für Schlüssel und Verbrauch, Standard `data/relay.db` |
| `RELAY_EUR_PER_USD` | Umrechnung der Anthropic-Preise, Standard `0.92` |
| `RELAY_MARKUP` | Aufschlag auf die Kosten, Standard `1.5` |
| `RELAY_MODELS` | erlaubte Modelle, Standard `claude-opus-5-5,claude-sonnet-5-5,claude-haiku-5-5` |

`GET /v1/balance` (mit dem Relais-Schlüssel) liefert Guthaben und Verbrauch in Euro.

## App koppeln

1. App öffnen → **„QR-Code scannen“** und den Code auf der Weboberfläche des Servers scannen
   (oder Adresse und Kopplungscode von Hand eingeben, **„Verbindung testen“**, **„Koppeln“**).
2. Einrichtungsassistent: Ziel, Gewicht, Wunschgewicht, Größe, Alter, Geschlecht, Aktivität und gewünschte Module.
   Die Tagesziele werden nach **Mifflin-St-Jeor** berechnet (mit aktiver Energie aus Apple Health, falls vorhanden) und lassen sich später ändern.
3. Optional Apple Health verbinden.

### Weitere Personen und Geräte

- **Weitere Person einladen** (*Einstellungen → Server*): Name eingeben → QR-Code bzw. Link (einmalig, 24 Stunden gültig).
  Die Person bekommt ein **eigenes Konto mit eigenem Zugang**; ihre Daten sind von deinen getrennt, keiner sieht die Daten des anderen.
- **Weiteres eigenes Gerät koppeln** (z. B. iPad): gleiches Konto, gleiche Daten.
- **Meine Geräte:** gekoppelte Geräte ansehen und einzelnen den Zugang entziehen (z. B. bei Verlust).
- Auf dem Server: `docker exec koerperkompass /koerperkompass invite "Name"`.

**Ohne Server ausprobieren:** „Demo ausprobieren“ auf dem Startbildschirm.

---

## App auf dein iPhone bringen

Solange die App noch nicht im App Store ist, gibt es zwei Wege:

**A) TestFlight (empfohlen, ohne Mac)** – braucht einen Apple-Developer-Account (99 €/Jahr):

1. In [App Store Connect](https://appstoreconnect.apple.com) unter *Apps → +* eine neue App anlegen: Bundle-ID `de.drdothouse.koerperkompass`
   (falls nicht auswählbar: vorher unter [developer.apple.com → Identifiers](https://developer.apple.com/account/resources/identifiers) anlegen, Fähigkeit **HealthKit** anhaken).
2. *Benutzer und Zugriff → Integrationen → App Store Connect API*: Schlüssel mit Rolle *App Manager* erzeugen, `.p8` herunterladen, Key-ID und Issuer-ID notieren.
3. Im GitHub-Repo unter *Settings → Secrets and variables → Actions* anlegen:
   `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (kompletter Inhalt der `.p8`).
4. *Actions → „TestFlight (iOS)“ → Run workflow*. Nach ca. 10–20 Minuten erscheint der Build in App Store Connect.
5. In App Store Connect unter *TestFlight* dich als **interne Testerin/internen Tester** eintragen, auf dem iPhone die App **TestFlight** installieren und Körperkompass dort installieren.

Danach lädt jeder Push mit Änderungen in `app/` automatisch eine neue Version hoch.

**Meldung aufs Handy (optional):** Mit dem Secret `NTFY_URL` (vollständige [ntfy](https://ntfy.sh)-Adresse samt Thema, z. B.
`https://ntfy.example.de/mein-thema`) meldet der Workflow am Ende jedes Laufs, ob der Build fertig oder gescheitert ist –
mit Buildnummer, erster Zeile des Commit-Texts und Link zum Lauf. Ist das Thema geschützt, zusätzlich `NTFY_TOKEN`
(Zugriffstoken) anlegen. Ohne `NTFY_URL` werden die beiden Schritte übersprungen.

**B) Direkt aus Xcode (Mac nötig):** iPhone per Kabel anschließen, `cd app && xcodegen generate && open Koerperkompass.xcodeproj`,
Team-ID in `app/Local.xcconfig` eintragen, oben das iPhone als Ziel wählen und ▶︎ drücken. Auf dem iPhone den Entwicklermodus aktivieren
(*Einstellungen → Datenschutz & Sicherheit → Entwicklermodus*).

---

## Module

| Modul | id | Felder | Quelle |
|---|---|---|---|
| Abenteuer | `quests` | – (berechnet aus allen anderen Modulen) | Quests, XP, Level |
| Ernährung | `nutrition` | kcal, protein, carbs, fat (+ meal, name, photo) | Eingabe, Foto |
| Gewicht & Maße | `body` | weight, bodyFat, leanMass, waist, hip, chest | Eingabe, Apple Health (Gewicht, Körperfett, fettfreie Masse – z. B. von Körperfettwaagen) |
| Aktivität & Schlaf | `activity` | steps, activeEnergy, sleepHours, restingHR, workoutMinutes | Apple Health |
| Übungen | `exercises` | reps, weight (+ exercise) | Eingabe |
| Getränke | `water` | hydration, kcal, caffeine, alcohol (+ drink, name, ml) | Eingabe, Schnell-Buttons, Trinkerinnerung |
| Training | `training` | minutes (+ name) | Eingabe (Beispielmodul) |
| Stimmung | `mood` | mood (1–7, + valence, feelings, areas, kind, time) | Eingabe, Apple Health „Gemütszustand“ (lesen und schreiben, ab iOS 18) |
| Schlaf | `sleep` | quality (1–5), hours (+ issues, time) | Eingabe, Coach-Vorschlag |
| Beschwerden | `symptoms` | severity (1–3, + symptom, name, time) | Eingabe, Coach-Vorschlag, Apple Health „Symptome“ (lesen und schreiben) |
| Rezepte | `recipes` | – (title, servings, ingredients, steps, notes, source, kcal/protein/carbs/fat pro Portion) | Reel-Link über Reelkoch, Rezepttext über Claude |

Module lassen sich in den Einstellungen ein- und ausschalten. Ein neues Modul ist eine neue Datei in App und Server plus ein Listeneintrag – siehe [CLAUDE.md](CLAUDE.md).

---

### Daten schützen

Einträge und Profil liegen nur Ende-zu-Ende-verschlüsselt in der Datenbank. Lesbar ist für jeden mit Zugriff auf den Container oder Host der Rest: Konten und Gerätenamen, Modul und Datum der Einträge, Spielerkarten, KI-Verbrauch, das App-Protokoll (falls eingeschaltet) und zwischengespeicherte Tondateien der Sprachausgabe (Tokens sind nur als Hash gespeichert). Darum:

- Dienst **nicht als root** betreiben, Datenverzeichnis `chmod 700` (siehe systemd-Beispiel oben).
- **Sicherungen verschlüsseln**, besonders wenn sie außer Haus liegen (z. B. Proxmox Backup Server mit Verschlüsselung oder verschlüsselte Archive).
- Am besten die Platte des Hosts verschlüsseln (Schutz bei Diebstahl).
- Als Betreiber siehst du bei allen Nutzern deines Servers, wann sie was für Einträge anlegen (nicht den Inhalt), und kannst zwischengespeicherte Sprachausgaben anhören – sag ihnen das. Wer das nicht möchte, nutzt „Nur auf diesem iPhone speichern“.

## Datenschutz

- Alle Daten liegen **nur auf deinem eigenen Server** und lokal auf deinem iPhone. Es gibt keine Analyse-, Werbe- oder Tracking-Dienste.
- **Apple Health:** Die App liest Health-Daten nur nach deiner Freigabe. An deinen Server gehen sie erst nach einer **ausdrücklichen Zustimmung** in der App.
- **Anonyme Verbesserungsdaten (freiwillig, standardmäßig aus):** Nur nach Zustimmung leitet dein Server anonyme Angaben zu Coach-Gesprächen (Stil, Modell, Antwortzeit; Texte nur mit zusätzlicher Freigabe und bereinigt) an die Entwickler weiter – ohne Kennung und ohne Gesundheitswerte.
- **Claude API (optional):** Nur wenn auf deinem Server ein eigener API-Key hinterlegt ist **und** du in der App **zugestimmt** hast, werden Fotos bzw. zusammengefasste Werte über deinen Server an Anthropic gesendet.
- **Wochenbericht:** wird nur auf dem iPhone berechnet. Die Zahlen stehen in der Mitteilung und damit je nach Einstellung auf dem Sperrbildschirm.
- Ausführlich: [PRIVACY.md](PRIVACY.md)

---

## Häufige Probleme und Lösungen

| Problem | Ursache und Lösung |
|---|---|
| **Neues iPhone oder zweites Gerät** | Auf dem alten Gerät *Einstellungen → Server → Weiteres eigenes Gerät koppeln* und den Code mit dem neuen scannen (oder auf dem Server `koerperkompass invite` für dasselbe Konto). Mit derselben Apple-ID und iCloud-Schlüsselbund ist der Schlüssel von selbst da und die Daten erscheinen nach dem ersten Abgleich. Sonst fragt die App nach Wiederherstellungsschlüssel oder Passwort. |
| **Die App fragt nach Wiederherstellungsschlüssel oder Passwort** | Der Schlüssel ist auf diesem Gerät nicht da (iCloud-Schlüsselbund aus oder andere Apple-ID). Wiederherstellungsschlüssel eingeben – die App zeigt ihn nach dem Einrichten einmal zum Sichern und später unter *Einstellungen → Verschlüsselung*. Sind Schlüsselbund, Wiederherstellungsschlüssel und Passwort alle verloren, kann niemand die Daten auf dem Server entschlüsseln, auch der Betreiber nicht. |
| **Meldung „Nur verschlüsselte Daten erlaubt – bitte die App aktualisieren“ (422)** | Der Server nimmt Einträge und Profil nur verschlüsselt an; die App-Version ist zu alt. App über TestFlight aktualisieren und erneut abgleichen – die Einträge liegen so lange sicher auf dem iPhone. |
| **„Für dieses Konto gibt es schon einen Tresor mit Daten“ (409)** | Auf dem Server liegen bereits verschlüsselte Daten dieses Kontos, das Gerät wollte einen neuen Schlüssel anlegen. Mit Passwort oder Wiederherstellungsschlüssel entsperren, statt neu einzurichten – so wird nichts überschrieben. |
| **„Tagesgrenze für KI-Anfragen erreicht“ (429)** | Die Kostenbremse des Servers (`KK_AI_DAILY_LIMIT`, Standard 200 je Nutzer und Tag). Am nächsten Tag geht es weiter; der Betreiber kann die Grenze anheben. |
| **„Eingabe zu lang“ (413)** | Eine Anfrage an die KI war größer als erlaubt (z. B. sehr langer Text oder zu große Fotos). Kürzen bzw. weniger Fotos auf einmal. |
| **Auswertung, Trainingsplan oder Rezept bricht nach einer Minute ab (504)** | Der Reverse Proxy wartet zu kurz – `proxy_read_timeout 300s` setzen (siehe [HTTPS über Reverse Proxy](#https-über-reverse-proxy)). |
| **Claude-Connector meldet sich ab** | Der Zugang gilt ein Jahr und wird durch eine neue Verbindung ersetzt. In Claude neu verbinden und in der App freigeben. Lehnt der Server die Anmeldung ab, steht der Grund im Server-Protokoll (erlaubt sind nur die Adressen von Claude, siehe [Claude-Connector](#claude-connector-mit-dem-eigenen-claude-abo)). |
| **Build bricht ab („killed“)** | Zu wenig Arbeitsspeicher beim Übersetzen – siehe [Auf Proxmox (LXC)](#auf-proxmox-lxc). |
| **Nichts wird abgeglichen** | *Einstellungen → Server → Verbindung testen*. Die App arbeitet ohne Server weiter und gleicht ab, sobald er wieder erreichbar ist. Auf dem Server zeigt das Protokoll (`docker compose logs`) je Anfrage Route und Status. |

### Hinweis für Testerinnen und Tester

Die App ist in der Testphase und kommt über TestFlight; neue Versionen erscheinen dort von selbst, sobald etwas geändert wurde.

- **Sichere deinen Wiederherstellungsschlüssel**, sobald die App ihn zeigt (z. B. in der Passwörter-App). Ohne ihn, ohne Passwort und ohne iCloud-Schlüsselbund sind die Daten auf dem Server verloren.
- Alle Werte sind Schätzungen und kein ärztlicher Rat.
- Rückmeldungen am besten mit Uhrzeit und dem, was du getan hast. Für die Fehlersuche gibt es unter *Einstellungen* das **Erweiterte Protokoll** (Abläufe ohne Gesundheitswerte) und – nur auf deinen ausdrücklichen Wunsch – die **lesbare Kopie** deiner Daten auf deinem eigenen Server; beides ist standardmäßig aus (siehe [PRIVACY.md](PRIVACY.md)).
- „Verbindung trennen“ löscht die Daten auf diesem iPhone, nicht auf dem Server. Der Schlüssel bleibt im iCloud-Schlüsselbund.

---

## API (kurz)

Alle Endpunkte außer `status`, `modules` und `pair` brauchen `Authorization: Bearer <token>`.

| Methode | Pfad | Zweck |
|---|---|---|
| GET | `/api/status` | Version, ob Claude aktiv ist, Stand der Schnittstelle (`api`, derzeit 2) |
| GET | `/api/modules` | Modul-Schema |
| POST | `/api/pair` | `{code, device}` → `{token}` |
| POST | `/api/invite` | `{sameUser}` → `{code}` |
| GET/PUT | `/api/profile` | Profil und Ziele |
| GET | `/api/entries?since=<rev>&limit=<n>` | Einträge seit Revision (Abgleich), in Seiten: `{entries, more, next}` – höchstens `limit` (bis 1000) Einträge und rund 4 MB je Seite, weiter mit `since=next`, solange `more`. Ohne `limit` (ältere App-Versionen) alles auf einmal als Liste |
| POST | `/api/entries` | Einträge anlegen/ändern/löschen (`deleted: true`), nur verschlüsselt (sonst 422). `rev` ist ein fortlaufender Zähler des Servers |
| GET/PUT | `/api/vault` | Tresor: der verschlüsselte Datenschlüssel. Ein anderer Tresor ersetzt einen vorhandenen nur bei leerem Konto (sonst 409) |
| GET/POST | `/api/export`, `/api/import` | alle Einträge und das Profil eines Nutzers als JSON – so verschlüsselt, wie sie auf dem Server liegen |
| POST | `/api/ai/photo`, `/api/ai/analysis`, `/api/ai/plan`, `/api/ai/next`, `/api/ai/coach`, `/api/ai/motivation`, `/api/ai/voice`, `/api/ai/meal` | nur mit `ANTHROPIC_API_KEY` |
| PUT | `/api/card` | eigene Spielerkarte (nur Spielwerte) |
| POST/GET/DELETE | `/api/friends/link`, `/api/friends`, `/api/friends/{id}` | Freundschaftslink, Freund hinzufügen, Freunde abrufen, beenden |
| POST/GET | `/api/fed/accept`, `/api/fed/card`, `/api/fed/remove` | **Server-zu-Server** (Föderation), abgesichert mit einem Schlüssel pro Freundschaft |

### Freundschaften zwischen Servern

Damit Freundschaften funktionieren, muss `KK_PUBLIC_URL` gesetzt und der Server **per HTTPS** von außen erreichbar sein.
Beim Annehmen eines Freundschaftslinks tauschen die beiden Server einen gemeinsamen Schlüssel aus; danach holt jeder Server
die Spielerkarte des Freundes direkt beim anderen Server ab. Es werden nur Spielwerte übertragen (Name, Level, Rang, Klasse,
Serie, Anzahl Erfolge/Workouts, Wochenwerte). Freunde von Freunden erscheinen nur, wenn der Freund „Meine Freunde zeigen“
und die dritte Person „Für Freunde meiner Freunde sichtbar“ eingeschaltet hat.

---

## Entwicklung

```bash
# Server
cd server && go run .
cd server && go vet ./... && go test ./...          # Prüfen und testen

# Rechenlogik der App (läuft auch unter Linux, ohne Xcode)
swift test --package-path app/KernTests

# App (macOS mit Xcode 26)
brew install xcodegen
cd app && xcodegen generate && open Koerperkompass.xcodeproj
```

Team-ID für die Signierung in `app/Local.xcconfig` eintragen (`DEVELOPMENT_TEAM = ABCDE12345`, wird nicht eingecheckt).

GitHub Actions: `server.yml` prüft und testet bei Änderungen in `server/` (`go vet`, `go test`) und baut dann das Docker-Image (`ghcr.io/drdothouse2106/koerperkompass`, amd64 und arm64). `testflight.yml` macht bei Änderungen in `app/` zuerst einen Schnelltest auf Linux (Syntax aller Swift-Dateien, Textkatalog, Rechenlogik), baut dann auf macOS die App und lädt sie zu TestFlight hoch.

## Verwendete freie Inhalte

- Übungen: [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (Unlicense, gemeinfrei)
- Muskelumrisse der Körperfigur: [react-body-highlighter](https://github.com/giavinh79/react-body-highlighter) (MIT, © 2020 GV79) – Lizenztext in `app/Koerperkompass/Core/BodyShapes.swift`
- Übungsvideos: [wger.de](https://wger.de) (Autor „Goulart“), Lizenz [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) – Zuordnung in `server/exercise_videos.json`, Videos werden unverändert gezeigt

## Lizenz

[MIT](LICENSE)
