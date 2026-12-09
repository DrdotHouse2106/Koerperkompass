# 🧭 Körperkompass

**Nutrition, weight, activity and sleep in one place – your data on your own server.**

Körperkompass has two parts:

- **iOS app** (`app/`) – one app for everyone on the App Store. SwiftUI, iOS 17+, no external dependencies.
- **Server** (`server/`) – **self-hosted by every user**: a single Go binary with SQLite, available as a Docker image.

There is no central service: the developers run no server and never see any data. Everyone is responsible for their own health data.

[Deutsche Version](README.md) · [Privacy](PRIVACY.md)

> ⚠️ **All values (calorie needs, nutrient estimates, analyses) are estimates only and no substitute for medical or nutritional advice.**

---

## What the app does

| | |
|---|---|
| 🍽 **Nutrition** | Daily goals, rings for protein/carbs/fat, 7-day chart, diary (breakfast, lunch, dinner, snack). **Describe or dictate freely** (“two doughnuts for breakfast”) – Claude Haiku or Apple Intelligence estimates the nutrients, you check before saving; frequent foods with one tap; **photo** of the plate or the package (the nutrition table is read, e.g. “half a pack”) |
| ⚖️ **Weight & measurements** | Weight, body fat, waist, hip, chest – with history and target weight |
| 🚶 **Activity & sleep** | Steps, active energy, sleep, resting heart rate and workouts from Apple Health |
| 🗺 **My plan** | Overview: weight path to the goal, BMI scale, daily goals, water and training |
| 🏁 **Adventure** | Gamification: character card (level, workouts, streak, class, rank), shareable player card with your own photo, achievements, week strip and 🔥 streak, daily quests, custom quests (e.g. reading, meditating), XP, levels, ranks (Wanderer → Legend), attributes (strength, endurance, recovery, discipline, balance) |
| 🧠 **Mood** | State of mind like Apple Health: from very unpleasant to very pleasant, feelings and areas of life, history; reads and writes “State of Mind” in Apple Health (iOS 18); the compass shows correlations with sleep and steps |
| 😴 **Sleep** | How well you slept (5 levels), duration (prefilled from Apple Health) and what disturbed you; the coach proposes the entry when you talk about it and adapts training and the day |
| 🤒 **Symptoms** | Symptoms of illness (stuffy nose, cough, headache, fever …) with severity like Apple Health “Symptoms” (read and write); the coach proposes entries when you mention them and adapts training advice |
| 📚 **Exercise library** | About 870 exercises ([free-exercise-db](https://github.com/yuhonas/free-exercise-db), public domain): filter by muscle group and your own equipment, body figure with primary (red) and secondary muscles (blue), alternating images, instructions (translated once by Claude), YouTube search, personal records and tiers |
| 📈 **Exercises** | Sets with reps and weight, history per exercise, tiers bronze → silver → gold → platinum |
| 🏋️ **Training programs** | 4-week programs with training and rest days, XP per session, templates or created personally by Claude; optional penalties for missed sessions |
| 📖 **Recipes** | Your own recipe collection: **paste a link** – detected automatically: a reel or video (Facebook, Instagram, TikTok, YouTube) goes to Reelkoch on your server, recipe websites are imported directly – or paste recipe text or a photo (cookbook page, screenshot); your own photo for the recipe, export as PDF or text. From Facebook, Instagram & co. directly via Share: a shortcut with the action “Save recipe from link” and “Show in Share Sheet”. Nutrition per serving, “Eaten” logs servings in nutrition, the coach suggests matching recipes. **Cook with the coach:** step-by-step help with questions by text or voice, “hands-free” listens again after each answer |
| 💧 **Drinks** | Water, coffee, tea, beer, wine, soft drinks … with one tap; drinking goal, caffeine, alcohol, calories count towards nutrition; **drink reminder** you can tick off right in the notification |
| 🏋️ **Training** | Own tab: today's session, recommendations matching goal and activity, nine ready-made programs. **Feedback after every session** (too easy / just right / too hard) adapts the next one – with Claude, based on history and logged sets |
| 🔔 **Reminders** | Motivational messages in the morning (optionally in the evening) – a different one every day, personal with name, streak and goal; drink reminder with changing texts; daily coach reminder |
| ✨ **Motivation** | Styles: **Gentle**, **Dark**. **Dark** (serious short stories about discipline, German/English/mixed, red keywords on black and white, read line by line in a deep voice). **Endless coach:** 10–30 minutes of uninterrupted monologue in the dark style over a soundscape, personal to your path, keeps playing with the screen locked. Endless quotes to swipe through, favourites, sharing, save as image. Shortcut “Motivation wallpaper” – with an automation and “Set Wallpaper” a new quote as wallpaper every day |
| 🎙 **Training coach (voice)** | Talk during training (“10 reps with 60 kilos, that was hard”): the set is logged, the answer read aloud, rest counted down, “Fire me up!” – selectable style: 🎖 Drill Sergeant, 💀 Drill Sergeant – Hardcore (crude, only after confirmation), ☠️ Drill Sergeant – No Mercy (gets personal, only after your own confirmation), 🤜 Buddy, 📣 Cheerleader, 🧘 Calm & factual. With Apple Intelligence on the iPhone, free and offline. Plus Siri: “Log water in Körperkompass” |
| 💬 **Health coach** | Personal coach (Claude) in a chat **or by voice** (microphone, answers are read aloud): knows profile, goals, food, drinks, weight and training, gives a daily briefing and concrete next steps. **Conversation mode:** talk hands-free – speak, pause briefly, the coach answers by voice and then listens again. Tell it what you ate, drank or weighed and it proposes the entries – one tap logs them. Daily reminder, history stays on the iPhone. Needs `ANTHROPIC_API_KEY` |
| 🧭 **Compass** | Analysis over 7/30/90 days: averages, trends, goal achievement, correlations (e.g. sleep ↔ calories). Optional detailed analysis with Claude |
| 📅 **Weekly report** | Once a week a notification with the most important numbers (weekday and time selectable), plus a page under Compass: the last 7 days against the 7 days before and one recommendation. Computed on the iPhone only – no server and no AI involved |
| 🤝 **Friends (decentralised)** | Friendships with users on your own or **other Körperkompass servers** – no central service. Friend list with player cards, weekly challenge with leaderboard, optionally friends of friends. Only game values are shared, never health data |
| 🔐 **End-to-end encryption** | Always on: entries and profile are encrypted on the iPhone, the server (and its operator) sees no content. The key lives in iCloud Keychain and is there automatically on your devices with the same Apple ID; plus a recovery key and, if you like, your own password |
| 📱 **iPhone only** | Optionally all data stays on the iPhone only: the server deletes its copy and only forwards to Claude and speech output (Settings → Storage) |
| 👥 **Multiple users** | Invite other people – each with their own account, own access and own data |
| ✈️ **Offline** | Local cache, syncs as soon as the server is reachable |
| 🎮 **Demo mode** | With sample data, no server needed |

Languages: German (default) and English.

### Screenshots

| Today | Nutrition | Compass | Settings |
|---|---|---|---|
| _placeholder_ | _placeholder_ | _placeholder_ | _placeholder_ |

---

## Server setup

### Docker Compose

```bash
mkdir koerperkompass && cd koerperkompass
curl -O https://raw.githubusercontent.com/DrdotHouse2106/Koerperkompass/main/server/docker-compose.yml
docker compose up -d
docker compose logs        # shows the pairing code
```

Then open `http://<server-ip>:8080` in a browser: the pairing code is shown there as a QR code as well.

**Environment variables** (all optional):

| Variable | Meaning |
|---|---|
| `ANTHROPIC_API_KEY` | your own Claude API key ([console.anthropic.com](https://console.anthropic.com)) for photo recognition and detailed analysis. Without a key there is only the local analysis. |
| `KK_PUBLIC_URL` | public address, e.g. `https://kompass.example.de` (for the QR code behind a reverse proxy) |
| `KK_MODEL` | Claude model for coach, photos, analysis and training (default `claude-opus-5-5`; cheaper: `claude-sonnet-5-5` or `claude-haiku-5-5`) |
| `KK_AI_DAILY_LIMIT` | cost brake: at most this many Claude calls per user and day (default `200`, `0` = unlimited). Beyond that the server answers 429 “Tagesgrenze für KI-Anfragen erreicht” (daily limit for AI requests reached) |
| `KK_MODEL_SMALL` | small model for the daily motivational messages (default `claude-haiku-5-5`) |
| `KK_TTS_WAKE_MAC`, `KK_TTS_WAKE_ADDR` | wake the speech PC via Wake-on-LAN when a coach starts (MAC address and broadcast target, e.g. `192.168.x.255:9`) |
| `KK_REELKOCH_URL`, `KK_REELKOCH_TOKEN`, `KK_REELKOCH_HOSTS` | optional: address and API token of [Reelkoch](https://github.com/DrdotHouse2106/Reelkoch) (token under Reelkoch → account) – recipes from reels/videos; which links count as video (default: Facebook, Instagram, TikTok, YouTube – for YouTube add `ERLAUBTE_HOSTS` in Reelkoch) |
| `KK_TTS_URL`, `KK_TTS_DIR`, `KK_TTS_VOICES` | speech services (Piper/Kartoffelbox, comma-separated, tried in order), folder for pre-rendered and cached sentences, voice per coach style (see `tools/tts/LIESMICH.md`, German) |
| `KK_TTS_CACHE_DAYS`, `KK_TTS_CACHE_MB` | cache for answers spoken live (subfolder `cache` in the audio folder): files are deleted after this many days (default `14`, `0` = do not cache at all) and the folder stays below this size (default `300` MB, oldest first). Pre-rendered sentences are not touched |
| `KK_BACKUP_KEEP` | this many nightly database backups are kept in the folder `backup` next to the database (default `7`, `0` = no backup) |
| `KK_ACCESS_LOG` | `off` logs server errors only. Otherwise one line per request with route, status and duration – without content, tokens, identifiers or IP addresses |
| `KK_CLAUDE_REDIRECTS` | additional allowed callback addresses for the Claude connector (comma-separated, full address); default: Claude only (`claude.ai`, `claude.com`) |
| `KK_TELEMETRY` | `off` disables forwarding anonymous improvement data to the developers (only relevant if users voluntarily turn it on in the app) |
| `KK_TELEMETRY_URL` | target for anonymous improvement data (default: the project's main server) |
| `KK_COLLECT`, `KK_COLLECT_TOKEN` | main server only: `KK_COLLECT=1` accepts anonymous data, fetch with `GET /api/collect` and `Authorization: Bearer <KK_COLLECT_TOKEN>` |
| `KK_TRUSTED_PROXY`, `KK_COLLECT_LIMIT` | main server: IP of your own reverse proxy (then its `X-Forwarded-For` counts) and requests per sender IP and hour for `/api/collect` (default 30). In addition: at most 1 MB per request, known fields only |
| `PORT` | port (default `8080`) |
| `KK_DB` | path of the SQLite file (in the image: `/data/koerperkompass.db`) |

Requests to Claude use the API's server-side fallback: if the model declines a request, a fallback model answers it.

### Apple Intelligence and Claude – who does what?

| Feature | Runs with | Cost |
|---|---|---|
| Voice coach during training, “adapt the session for me”, daily personal messages | 🍏 Apple Intelligence **on the iPhone** (iOS 26, iPhone 15 Pro or newer) – offline, data never leaves the device | €0 |
| Siri: “Log water in Körperkompass” | 🍏 Shortcuts | €0 |
| Coach chat, analyses, new training programs, photo nutrients | ☁️ Claude via your server (`ANTHROPIC_API_KEY`) | see below |

Without Apple Intelligence (older iPhones) **Claude Haiku** (`KK_MODEL_SMALL`) takes over everything around training – training coach,
adapting sessions, messages – for fractions of a cent per answer. Without a Claude key the training coach only recognises reps and weight.

### Natural voices from your own server (optional)

Instead of the iPhone voice your server can let the coaches speak – with **Piper** (fast, any CPU) and/or
**Kartoffelbox** (very natural, graphics card recommended), each coach style with its own tone. Fixed phrases can be rendered
in advance. Everything stays in your home network, no running costs. Guide (German): [tools/tts/LIESMICH.md](tools/tts/LIESMICH.md).

### What does the Claude API cost?

Billing goes through your own Anthropic account, by tokens used. Rough figures per call (as of November 2026,
including thinking tokens; actual costs vary with the amount of data):

| Feature | Opus 5.5 (default) | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| Coach message | approx. 3–6 ct | approx. 1.5–3 ct | approx. 0.1 ct |
| Photo estimate | approx. 1–2 ct | approx. 0.5–1 ct | < 0.1 ct |
| Adapt next session / create program | approx. 3–10 ct | approx. 1.5–5 ct | approx. 0.2 ct |
| Analysis (compass) | approx. 3–6 ct | approx. 1.5–3 ct | approx. 0.1 ct |
| Motivational messages (once a day, always Haiku) | – | – | approx. 0.05 ct |

Example: 3 photos, 5 coach messages and 1 training adjustment per day ≈ 30 ct/day with Opus (≈ €9/month),
≈ 15 ct/day with Sonnet (≈ €4–5/month), < 1 ct/day with Haiku. `KK_MODEL=claude-sonnet-5-5` halves the cost with a
barely noticeable difference in quality. You can set a monthly spend limit in the Anthropic Console.

**Cost brake:** the server allows at most `KK_AI_DAILY_LIMIT` Claude calls per user and day (default 200) and limits the
size of all inputs (requests that are too large: 413). When the limit is reached the app reports “Tagesgrenze für
KI-Anfragen erreicht” – it continues the next day (server time). Count and limit are shown under Settings → AI usage
(`GET /api/usage`: `today`, `limit`).

**Caching at Claude:** the fixed rules of a task (about 2000 tokens for the coach) are sent to Claude as a separate block
with `cache_control`, the changing data after it. If the next request follows within about five minutes, Anthropic bills
that beginning at a fraction of the price. The server counts these tokens separately (`GET /api/usage`: `cacheRead`, `cacheWrite`).

### Proxmox (LXC)

**Option A – Docker in an LXC:** create a Debian 12 container (unprivileged, enable the *nesting* option), then:

```bash
apt update && apt install -y docker.io docker-compose-plugin curl
```

and continue as with Docker Compose.

**Option B – without Docker:** create a Debian 12 container, then:

```bash
apt update && apt install -y golang git
git clone https://github.com/DrdotHouse2106/Koerperkompass.git /opt/kk-src
cd /opt/kk-src/server
# Little RAM (e.g. LXC with 4 GB, /tmp in RAM): put intermediate files on disk and use one core only
export GOCACHE=/var/tmp/go-cache GOTMPDIR=/var/tmp GOMAXPROCS=1
CGO_ENABLED=0 go build -p 1 -trimpath -ldflags "-s -w -X main.version=$(git rev-parse --short=7 HEAD)" -o /usr/local/bin/koerperkompass .
# Its own user instead of root; data readable by this user only
useradd --system --home /var/lib/koerperkompass --shell /usr/sbin/nologin koerperkompass
install -d -m 700 -o koerperkompass -g koerperkompass /var/lib/koerperkompass
install -m 600 /dev/null /etc/koerperkompass.env   # put keys here, e.g. ANTHROPIC_API_KEY=…
cat > /etc/systemd/system/koerperkompass.service <<'EOF'
[Unit]
Description=Körperkompass server
After=network.target

[Service]
User=koerperkompass
Environment=KK_DB=/var/lib/koerperkompass/koerperkompass.db
EnvironmentFile=-/etc/koerperkompass.env
ExecStart=/usr/local/bin/koerperkompass
Restart=always
# Sandboxing: only the data directory is writable, new files readable by the service only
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
journalctl -u koerperkompass   # pairing code
```

> If the server needs a newer Go version than Debian ships, install Go from [go.dev/dl](https://go.dev/dl/).
>
> **Common problem – build aborts (“killed”/OOM):** the compiler needs about 2.5 GB RAM for the Claude SDK, and in an LXC `/tmp`
> is often a tmpfs in memory. That is why `GOCACHE`/`GOTMPDIR` point to the disk above and the build uses `GOMAXPROCS=1` and `-p 1` –
> or give the container more RAM temporarily, or use the Docker option.
>
> **Update:** `cd /opt/kk-src && git pull`, repeat the build command, `systemctl restart koerperkompass`. The database is extended automatically at start.

### HTTPS via reverse proxy

The app requires HTTPS (exception: `http://` in the local network for testing). Do **not** expose the server unprotected to the internet – put it behind a reverse proxy with a certificate.

**Caddy** (`Caddyfile`, the certificate comes automatically):

```
kompass.example.de {
    reverse_proxy 192.168.1.20:8080
}
```

**Nginx Proxy Manager:**

1. *Hosts → Proxy Hosts → Add Proxy Host*
2. Domain: `kompass.example.de`, scheme `http`, forward hostname/IP: IP of the server, port `8080`
3. Tab *SSL*: “Request a new SSL Certificate”, enable *Force SSL* and *HTTP/2*
4. Tab *Advanced* (for photos and longer Claude answers):
   ```
   client_max_body_size 20m;
   proxy_read_timeout 300s;
   proxy_send_timeout 300s;
   ```

> **Other nginx proxies (e.g. Plesk):** the same three lines in the additional nginx directives. Without them nginx aborts
> requests after 60 s (error 504) – for example detailed analyses, training plans or recipes with several variants.

Then set `KK_PUBLIC_URL=https://kompass.example.de` so the QR code contains the right address.

Alternatively without an open port: a VPN (WireGuard, Tailscale) and the address inside the VPN.

### Backup

All data is stored in **one SQLite file** (`data/koerperkompass.db`, plus `-wal`/`-shm` where present).

- **Built in:** every night around 3 a.m. (and at start if there is none for today) the server stores a complete copy
  as `data/backup/koerperkompass-YYYY-MM-DD.db` and keeps the newest 7 (`KK_BACKUP_KEEP`). This protects against a
  damaged file or a mistake – **not** against a failing disk: copy the folder `data/backup/` to another device regularly.
- **By hand:** stop the container briefly and copy the folder `data/`:
  `docker compose stop && cp -a data backup-$(date +%F) && docker compose start`
- **While running:** `sqlite3 data/koerperkompass.db ".backup backup.db"`
- **Restore:** stop the container, put the backup you want in place as `data/koerperkompass.db` (delete existing
  `-wal`/`-shm` files), start the container.

Entries and profile are **end-to-end encrypted** in every backup – readable only with the key from the app
(iCloud Keychain, recovery key or password). The same goes for `GET /api/export`: it returns a user's encrypted
entries. A **readable** copy is only available in the app under *Settings → Data → Export*.

---

## Claude connector (with your own Claude subscription)

Körperkompass can be added in the Claude app or on claude.ai as a **custom connector**. You then talk to your data
there – through your own Claude subscription – and let Claude log food, drinks, weight, mood or symptoms.

1. App: Settings → Claude API → **Claude connector**, copy the address (`<KK_PUBLIC_URL>/mcp`).
2. Claude: Settings → Connectors → Add custom connector → “Connect”.
3. On the sign-in page tap “Open in Körperkompass” (or enter the code in the app). The app shows who is asking and where
   the access goes (e.g. `claude.ai`); then allow. Only allow what you have just started yourself.

**Security:** the server only hands sign-in codes to Claude's callback addresses
(`https://claude.ai/api/mcp/auth_callback` and `https://claude.com/api/mcp/auth_callback`); other clients are rejected
at registration (this shows up in the server log). Add further addresses with `KK_CLAUDE_REDIRECTS` (comma-separated,
the full address each). For **Claude Code** (signs in via your own computer with a changing port):
`KK_CLAUDE_REDIRECTS=http://localhost/callback,http://127.0.0.1/callback` – an entry for `localhost` or `127.0.0.1`
without a port matches any port. This is deliberately not the default: any program on the computer of whoever starts the
sign-in can reach such an address.
The access token is valid for one year; reconnect in Claude afterwards. A new connection replaces the old one. Allowing
never turns on “Send data to Claude” by itself – without that consent the app allows nothing, and if you turn it off
later, the app clears the summary on the server at the next sync.

**Encryption:** the app creates a share key and uses it to upload an encrypted summary (today, last 7 days, goals –
refreshed at every sync). The key only exists inside the access token Claude receives; the server stores just a check
value. Only while Claude is asking does the server decrypt the summary in memory. Entries from Claude are also stored
encrypted in the inbox until the app picks them up. Requirement: `KK_PUBLIC_URL` is set and the server is reachable via
HTTPS (including `/mcp`, `/oauth/…` and `/.well-known/oauth-…`).

## AI relay (central AI service)

If you have no Claude key of your own, you can use AI through a central relay. The relay is the same binary in a second
role: it checks a relay key with credit, forwards the request to Anthropic with the relay operator's Claude key, counts
the tokens from the response and deducts the cost. **Content is neither stored nor logged.** Only requests as the
Körperkompass server makes them are allowed (no streaming, allowed models, `max_tokens` ≤ 16000).

**Connect a Körperkompass server to the relay** – instead of your own Claude key:

```bash
ANTHROPIC_BASE_URL=https://ki.example.org
ANTHROPIC_API_KEY=kkr_…            # relay key
```

**Run a relay:**

```bash
ANTHROPIC_API_KEY=sk-ant-…  RELAY_DB=/var/lib/kk-relay/relay.db  koerperkompass relay
koerperkompass relay-key add <name> 10      # new key with €10 credit (shown only once)
koerperkompass relay-key topup <name> 10    # top up
koerperkompass relay-key list               # credit and usage
```

| Variable | Meaning |
|---|---|
| `RELAY_ADDR` | address, default `:8090` (put it behind a reverse proxy with HTTPS) |
| `RELAY_DB` | SQLite file for keys and usage, default `data/relay.db` |
| `RELAY_EUR_PER_USD` | conversion of the Anthropic prices, default `0.92` |
| `RELAY_MARKUP` | markup on the cost, default `1.5` |
| `RELAY_MODELS` | allowed models, default `claude-opus-5-5,claude-sonnet-5-5,claude-haiku-5-5` |

`GET /v1/balance` (with the relay key) returns credit and usage in euros.

## Pairing the app

1. Open the app → **“Scan QR code”** and scan the code on the server's web page
   (or enter address and pairing code by hand, **“Test connection”**, **“Pair”**).
2. Setup assistant: goal, weight, target weight, height, age, sex, activity and the modules you want.
   Daily goals are calculated with **Mifflin-St Jeor** (with active energy from Apple Health if available) and can be changed later.
3. Optionally connect Apple Health.

### More people and devices

- **Invite another person** (*Settings → Server*): enter a name → QR code or link (single use, valid for 24 hours).
  The person gets their **own account with their own access**; their data is separate from yours, nobody sees the other's data.
- **Pair another device of mine** (e.g. an iPad): same account, same data.
- **My devices:** see paired devices and revoke access for individual ones (e.g. after a loss).
- On the server: `docker exec koerperkompass /koerperkompass invite "Name"`.

**Try it without a server:** “Try the demo” on the start screen.

---

## Getting the app onto your iPhone

As long as the app is not on the App Store yet, there are two ways:

**A) TestFlight (recommended, no Mac needed)** – requires an Apple Developer account (€99/year):

1. In [App Store Connect](https://appstoreconnect.apple.com) create a new app under *Apps → +*: bundle ID `de.drdothouse.koerperkompass`
   (if it cannot be selected: create it first under [developer.apple.com → Identifiers](https://developer.apple.com/account/resources/identifiers) and tick the **HealthKit** capability).
2. *Users and Access → Integrations → App Store Connect API*: create a key with the role *App Manager*, download the `.p8`, note key ID and issuer ID.
3. In the GitHub repo under *Settings → Secrets and variables → Actions* create:
   `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (the complete content of the `.p8`).
4. *Actions → “TestFlight (iOS)” → Run workflow*. After about 10–20 minutes the build appears in App Store Connect.
5. In App Store Connect under *TestFlight* add yourself as an **internal tester**, install the **TestFlight** app on the iPhone and install Körperkompass from there.

After that every push with changes in `app/` uploads a new version automatically.

**Phone notification (optional):** with the secret `NTFY_URL` (full [ntfy](https://ntfy.sh) address including the topic, e.g.
`https://ntfy.example.de/my-topic`) the workflow reports at the end of every run whether the build finished or failed –
with build number, first line of the commit message and a link to the run. If the topic is protected, also create
`NTFY_TOKEN` (access token). Without `NTFY_URL` these steps are skipped.

**B) Straight from Xcode (Mac required):** connect the iPhone by cable, `cd app && xcodegen generate && open Koerperkompass.xcodeproj`,
enter your team ID in `app/Local.xcconfig`, select the iPhone as target at the top and press ▶︎. Enable developer mode on the iPhone
(*Settings → Privacy & Security → Developer Mode*).

---

## Modules

| Module | id | Fields | Source |
|---|---|---|---|
| Adventure | `quests` | – (computed from all other modules) | quests, XP, levels |
| Nutrition | `nutrition` | kcal, protein, carbs, fat (+ meal, name, photo) | input, photo |
| Weight & measurements | `body` | weight, bodyFat, leanMass, waist, hip, chest | input, Apple Health (weight, body fat, lean mass – e.g. from body-fat scales) |
| Activity & sleep | `activity` | steps, activeEnergy, sleepHours, restingHR, workoutMinutes | Apple Health |
| Exercises | `exercises` | reps, weight (+ exercise) | input |
| Drinks | `water` | hydration, kcal, caffeine, alcohol (+ drink, name, ml) | input, quick buttons, drink reminder |
| Training | `training` | minutes (+ name) | input (example module) |
| Mood | `mood` | mood (1–7, + valence, feelings, areas, kind, time) | input, Apple Health “State of Mind” (read and write, from iOS 18) |
| Sleep | `sleep` | quality (1–5), hours (+ issues, time) | input, coach proposal |
| Symptoms | `symptoms` | severity (1–3, + symptom, name, time) | input, coach proposal, Apple Health “Symptoms” (read and write) |
| Recipes | `recipes` | – (title, servings, ingredients, steps, notes, source, kcal/protein/carbs/fat per serving) | reel link via Reelkoch, recipe text via Claude |

Modules can be switched on and off in Settings. A new module is one new file in the app and one in the server plus a list entry – see [CLAUDE.md](CLAUDE.md) (German).

---

### Protecting the data

Entries and profile are stored in the database end-to-end encrypted only. Anyone with access to the container or host can read the rest: accounts and device names, module and date of entries, player cards, AI usage, the app log (if enabled) and cached audio files of the speech output (tokens are stored as hashes only). Therefore:

- Do **not run the service as root**, data directory `chmod 700` (see the systemd example above).
- **Encrypt backups**, especially when they are kept off-site (e.g. Proxmox Backup Server with encryption, or encrypted archives).
- Ideally encrypt the host's disk (protection against theft).
- As the operator you can see when the users of your server create which kind of entry (not the content) and you can listen to cached speech output – tell them. Anyone who does not want that uses “Store only on this iPhone”.

## Privacy

- All data is stored **only on your own server** and locally on your iPhone. There are no analytics, advertising or tracking services.
- **Apple Health:** the app reads Health data only with your permission. It is sent to your server only after **explicit consent** in the app.
- **Anonymous improvement data (voluntary, off by default):** only after consent does your server forward anonymous information about coach conversations (style, model, response time; texts only with additional consent and cleaned) to the developers – without an identifier and without health values.
- **Claude API (optional):** only if your server has its own API key **and** you **consented** in the app are photos or summarised values sent to Anthropic via your server.
- **Weekly report:** computed on the iPhone only. The numbers are in the notification and therefore, depending on your settings, on the lock screen.
- Details: [PRIVACY.md](PRIVACY.md)

---

## Common problems and solutions

| Problem | Cause and solution |
|---|---|
| **New iPhone or second device** | On the old device *Settings → Server → Pair another device of mine* and scan the code with the new one (or `koerperkompass invite` on the server for the same account). With the same Apple ID and iCloud Keychain the key is there automatically and the data appears after the first sync. Otherwise the app asks for the recovery key or password. |
| **The app asks for the recovery key or password** | The key is not on this device (iCloud Keychain off or a different Apple ID). Enter the recovery key – the app shows it once for saving after setup and later under *Settings → Encryption*. If Keychain, recovery key and password are all lost, nobody can decrypt the data on the server, not even the operator. |
| **Message “Nur verschlüsselte Daten erlaubt – bitte die App aktualisieren” (422)** | The server only accepts encrypted entries and profiles; the app version is too old. Update the app via TestFlight and sync again – until then the entries are safe on the iPhone. |
| **“Für dieses Konto gibt es schon einen Tresor mit Daten” (409)** | The server already holds encrypted data for this account and the device tried to create a new key. Unlock with password or recovery key instead of setting up anew – this way nothing is overwritten. |
| **“Tagesgrenze für KI-Anfragen erreicht” (429)** | The server's cost brake (`KK_AI_DAILY_LIMIT`, default 200 per user and day). It continues the next day; the operator can raise the limit. |
| **“Eingabe zu lang” (413)** | A request to the AI was larger than allowed (e.g. a very long text or photos that are too large). Shorten it or send fewer photos at once. |
| **Analysis, training plan or recipe aborts after a minute (504)** | The reverse proxy does not wait long enough – set `proxy_read_timeout 300s` (see [HTTPS via reverse proxy](#https-via-reverse-proxy)). |
| **The Claude connector signs out** | Access is valid for one year and is replaced by a new connection. Reconnect in Claude and allow it in the app. If the server rejects the sign-in, the reason is in the server log (only Claude's addresses are allowed, see [Claude connector](#claude-connector-with-your-own-claude-subscription)). |
| **Build aborts (“killed”)** | Not enough memory while compiling – see [Proxmox (LXC)](#proxmox-lxc). |
| **Nothing syncs** | *Settings → Server → Test connection*. The app keeps working without the server and syncs as soon as it is reachable again. On the server the log (`docker compose logs`) shows route and status per request. |

### Note for testers

The app is in its test phase and is distributed via TestFlight; new versions appear there automatically whenever something has changed.

- **Save your recovery key** as soon as the app shows it (e.g. in the Passwords app). Without it, without a password and without iCloud Keychain the data on the server is lost.
- All values are estimates and not medical advice.
- Feedback works best with the time and what you did. For troubleshooting, *Settings* offers the **Extended log** (activity without health values) and – only at your explicit request – the **readable copy** of your data on your own server; both are off by default (see [PRIVACY.md](PRIVACY.md)).
- “Disconnect” deletes the data on this iPhone, not on the server. The key stays in iCloud Keychain.

---

## API (short)

All endpoints except `status`, `modules` and `pair` need `Authorization: Bearer <token>`.

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/status` | version, whether Claude is active, interface level (`api`, currently 2) |
| GET | `/api/modules` | module schema |
| POST | `/api/pair` | `{code, device}` → `{token}` |
| POST | `/api/invite` | `{sameUser}` → `{code}` |
| GET/PUT | `/api/profile` | profile and goals |
| GET | `/api/entries?since=<rev>&limit=<n>` | entries since a revision (sync), in pages: `{entries, more, next}` – at most `limit` (up to 1000) entries and about 4 MB per page, continue with `since=next` while `more`. Without `limit` (older app versions) everything at once as a list |
| POST | `/api/entries` | create/change/delete entries (`deleted: true`), encrypted only (otherwise 422). `rev` is a running counter of the server |
| GET/PUT | `/api/vault` | vault: the encrypted data key. A different vault replaces an existing one only for an empty account (otherwise 409) |
| GET/POST | `/api/export`, `/api/import` | all entries and the profile of a user as JSON – encrypted, just as they are stored on the server |
| POST | `/api/ai/photo`, `/api/ai/analysis`, `/api/ai/plan`, `/api/ai/next`, `/api/ai/coach`, `/api/ai/motivation`, `/api/ai/voice`, `/api/ai/meal` | only with `ANTHROPIC_API_KEY` |
| PUT | `/api/card` | your own player card (game values only) |
| POST/GET/DELETE | `/api/friends/link`, `/api/friends`, `/api/friends/{id}` | friendship link, add a friend, fetch friends, end a friendship |
| POST/GET | `/api/fed/accept`, `/api/fed/card`, `/api/fed/remove` | **server to server** (federation), secured with one key per friendship |

### Friendships between servers

For friendships to work, `KK_PUBLIC_URL` must be set and the server must be reachable from outside **via HTTPS**.
When a friendship link is accepted, the two servers exchange a shared key; after that each server fetches the friend's
player card directly from the other server. Only game values are transferred (name, level, rank, class, streak, number of
achievements/workouts, weekly values). Friends of friends only appear if the friend has turned on “Show my friends” and
the third person “Visible to friends of my friends”.

---

## Development

```bash
# Server
cd server && go run .
cd server && go vet ./... && go test ./...          # check and test

# Pure calculation logic of the app (also runs on Linux, without Xcode)
swift test --package-path app/KernTests

# App (macOS with Xcode 26)
brew install xcodegen
cd app && xcodegen generate && open Koerperkompass.xcodeproj
```

Enter your team ID for signing in `app/Local.xcconfig` (`DEVELOPMENT_TEAM = ABCDE12345`, not checked in).

GitHub Actions: `server.yml` checks and tests on changes in `server/` (`go vet`, `go test`) and then builds the Docker image (`ghcr.io/drdothouse2106/koerperkompass`, amd64 and arm64). `testflight.yml` first runs a quick test on Linux on changes in `app/` (syntax of all Swift files, string catalog, calculation logic), then builds the app on macOS and uploads it to TestFlight.

## Free content used

- Exercises: [free-exercise-db](https://github.com/yuhonas/free-exercise-db) (Unlicense, public domain)
- Muscle outlines of the body figure: [react-body-highlighter](https://github.com/giavinh79/react-body-highlighter) (MIT, © 2020 GV79) – licence text in `app/Koerperkompass/Core/BodyShapes.swift`
- Exercise videos: [wger.de](https://wger.de) (author “Goulart”), licence [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) – mapping in `server/exercise_videos.json`, videos are shown unchanged

## License

[MIT](LICENSE)
