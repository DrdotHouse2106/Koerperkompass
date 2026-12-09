package main

import (
	"bytes"
	"database/sql"
	"fmt"
	"log"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func writeAged(t *testing.T, path string, size int, age time.Duration, now time.Time) {
	t.Helper()
	os.MkdirAll(filepath.Dir(path), 0o750)
	if err := os.WriteFile(path, make([]byte, size), 0o640); err != nil {
		t.Fatal(err)
	}
	os.Chtimes(path, now.Add(-age), now.Add(-age))
}

func exists(path string) bool { _, err := os.Stat(path); return err == nil }

func TestTonspeicherAufraeumen(t *testing.T) {
	testServer(t)
	now := time.Now()
	day := 24 * time.Hour
	cache := ttsCacheDir()
	// Altersgrenze (Standard 14 Tage): nur im Ordner „cache“, nur WAV-Dateien
	writeAged(t, filepath.Join(cache, "neu.wav"), 1000, time.Hour, now)
	writeAged(t, filepath.Join(cache, "dreizehn.wav"), 1000, 13*day, now)
	writeAged(t, filepath.Join(cache, "fuenfzehn.wav"), 1000, 15*day, now)
	writeAged(t, filepath.Join(cache, "notiz.txt"), 1000, 100*day, now)
	writeAged(t, filepath.Join(ttsDir(), "vorab.wav"), 1000, 400*day, now) // vorab gerendert: bleibt immer
	if n, freed := pruneTTS(now); n != 1 || freed != 1000 {
		t.Errorf("nach Alter: %d Dateien, %d Bytes gelöscht – erwartet 1 und 1000", n, freed)
	}
	for name, want := range map[string]bool{"cache/neu.wav": true, "cache/dreizehn.wav": true, "cache/fuenfzehn.wav": false, "cache/notiz.txt": true, "vorab.wav": true} {
		if exists(filepath.Join(ttsDir(), name)) != want {
			t.Errorf("%s: vorhanden %v, erwartet %v", name, !want, want)
		}
	}
	// Kürzere Frist per Umgebungsvariable
	t.Setenv("KK_TTS_CACHE_DAYS", "7")
	if n, _ := pruneTTS(now); n != 1 || exists(filepath.Join(cache, "dreizehn.wav")) {
		t.Errorf("mit 7 Tagen: %d gelöscht, erwartet 1 (dreizehn.wav)", n)
	}

	// Größengrenze: das Älteste geht zuerst, bis es passt
	t.Setenv("KK_TTS_CACHE_DAYS", "14")
	t.Setenv("KK_TTS_CACHE_MB", "2")
	os.Remove(filepath.Join(cache, "neu.wav"))
	for i := 0; i < 5; i++ { // je 600 KB, a0 am neuesten
		writeAged(t, filepath.Join(cache, fmt.Sprintf("a%d.wav", i)), 600<<10, time.Duration(i+1)*time.Hour, now)
	}
	if n, freed := pruneTTS(now); n != 2 || freed != 2*600<<10 {
		t.Errorf("nach Größe: %d Dateien, %d Bytes gelöscht – erwartet 2 Dateien", n, freed)
	}
	for i := 0; i < 5; i++ {
		if exists(filepath.Join(cache, fmt.Sprintf("a%d.wav", i))) != (i < 3) {
			t.Errorf("a%d.wav: falsch behalten oder gelöscht", i)
		}
	}
	if !exists(filepath.Join(ttsDir(), "vorab.wav")) {
		t.Errorf("vorab gerenderte Datei gelöscht")
	}
	// Ohne Ordner passiert nichts
	os.RemoveAll(cache)
	if n, _ := pruneTTS(now); n != 0 {
		t.Errorf("ohne Ordner: %d gelöscht", n)
	}
}

// Gesprochene Antworten landen im Ordner „cache“ (nicht bei den vorab gerenderten), „privat“ und
// KK_TTS_CACHE_DAYS=0 speichern nichts.
func TestTonspeicherOrt(t *testing.T) {
	h, token := testServer(t)
	wav := append([]byte("RIFF"), make([]byte, 100)...)
	calls := 0
	svc := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { calls++; w.Write(wav) }))
	defer svc.Close()
	t.Setenv("KK_TTS_URL", svc.URL)
	say := func(text string, private bool) {
		t.Helper()
		if code, body := call(t, h, "POST", "/api/tts", token, map[string]any{"text": text, "persona": "coach", "private": private}); code != 200 || !bytes.Equal(body, wav) {
			t.Fatalf("Sprachausgabe %q: Status %d", text, code)
		}
	}
	say("Hallo", false)
	say("Hallo", false) // zweites Mal aus dem Zwischenspeicher
	file := ttsKey("coach", "Hallo") + ".wav"
	if calls != 1 || !exists(filepath.Join(ttsCacheDir(), file)) || exists(filepath.Join(ttsDir(), file)) {
		t.Errorf("Zwischenspeicher: %d Aufrufe beim Sprachdienst, Datei im cache-Ordner %v", calls, exists(filepath.Join(ttsCacheDir(), file)))
	}
	say("Privat", true)
	t.Setenv("KK_TTS_CACHE_DAYS", "0")
	say("Ohne Speicher", false)
	if list, _ := os.ReadDir(ttsCacheDir()); len(list) != 1 {
		t.Errorf("im Zwischenspeicher liegen %d Dateien, erwartet 1", len(list))
	}
	// Vorab gerenderte Sätze werden weiter direkt aus dem Tonordner geliefert
	os.WriteFile(filepath.Join(ttsDir(), ttsKey("coach", "Vorab")+".wav"), wav, 0o640)
	say("Vorab", false)
	if calls != 3 {
		t.Errorf("%d Aufrufe beim Sprachdienst, erwartet 3", calls)
	}
}

func TestSicherung(t *testing.T) {
	h, token := testServer(t)
	call(t, h, "POST", "/api/entries", token, []Entry{entry("a"), entry("b")})
	dir := filepath.Join(dataDir(), "backup")
	now := time.Date(2026, 12, 9, 3, 0, 0, 0, time.Local)
	// Ältere Sicherungen: zehn Tage zurück
	os.MkdirAll(dir, 0o700)
	for i := 1; i <= 10; i++ {
		os.WriteFile(filepath.Join(dir, "koerperkompass-"+now.AddDate(0, 0, -i).Format("2006-01-02")+".db"), []byte("alt"), 0o600)
	}
	os.WriteFile(filepath.Join(dir, "eigene-notiz.txt"), []byte("bleibt"), 0o600)

	file, err := backupDB(now)
	if err != nil || file != filepath.Join(dir, "koerperkompass-2026-12-09.db") {
		t.Fatalf("Sicherung: %q, %v", file, err)
	}
	// Die Sicherung ist eine vollständige, lesbare Datenbank mit denselben Einträgen
	b, err := sql.Open("sqlite", file)
	if err != nil {
		t.Fatal(err)
	}
	var n, users int
	var check string
	b.QueryRow(`SELECT COUNT(*) FROM entries`).Scan(&n)
	b.QueryRow(`SELECT COUNT(*) FROM users`).Scan(&users)
	b.QueryRow(`PRAGMA integrity_check`).Scan(&check)
	b.Close()
	if n != 2 || users != 1 || check != "ok" {
		t.Errorf("Sicherung enthält %d Einträge, %d Nutzer, Prüfung %q", n, users, check)
	}
	if info, _ := os.Stat(file); info.Mode().Perm() != 0o600 {
		t.Errorf("Rechte der Sicherung: %v, erwartet 0600", info.Mode().Perm())
	}
	// Aufbewahrung: die neuesten 7, Fremdes bleibt liegen
	list, _ := filepath.Glob(filepath.Join(dir, "koerperkompass-*.db"))
	if len(list) != 7 || !exists(filepath.Join(dir, "koerperkompass-2026-12-03.db")) || exists(filepath.Join(dir, "koerperkompass-2026-12-02.db")) || !exists(filepath.Join(dir, "eigene-notiz.txt")) {
		t.Errorf("Aufbewahrung: %d Sicherungen %v", len(list), list)
	}
	// Am selben Tag keine zweite, am nächsten Tag die nächste
	if file, err := backupDB(now.Add(2 * time.Hour)); file != "" || err != nil {
		t.Errorf("zweite Sicherung am selben Tag: %q, %v", file, err)
	}
	if file, _ := backupDB(now.AddDate(0, 0, 1)); !strings.HasSuffix(file, "2026-12-10.db") {
		t.Errorf("Sicherung am Folgetag: %q", file)
	}
	// Die Datenbank ist danach weiter benutzbar
	if code, _ := call(t, h, "POST", "/api/entries", token, []Entry{entry("c")}); code != http.StatusNoContent {
		t.Errorf("Schreiben nach der Sicherung: Status %d", code)
	}
	// Abschaltbar
	t.Setenv("KK_BACKUP_KEEP", "0")
	if file, err := backupDB(now.AddDate(0, 0, 5)); file != "" || err != nil {
		t.Errorf("abgeschaltete Sicherung: %q, %v", file, err)
	}
}

// Das Zugriffsprotokoll nennt Route, Status und Dauer – aber weder Codes aus der Adresse noch Tokens oder Inhalte.
func TestZugriffsprotokoll(t *testing.T) {
	h, token := testServer(t)
	var buf bytes.Buffer
	log.SetOutput(&buf)
	defer log.SetOutput(os.Stderr)
	lh := h // routes() protokolliert selbst
	call(t, lh, "GET", "/oauth/wait?req=GEHEIM12", "", nil)
	call(t, lh, "DELETE", "/api/claude/inbox/kennung-4711", token, nil)
	call(t, lh, "POST", "/api/entries", token, []Entry{entry("inhalt-geheim")})
	call(t, lh, "GET", "/gibt/es/nicht?x=GEHEIM", "", nil)
	out := buf.String()
	for _, want := range []string{"GET /oauth/wait → 200", "DELETE /api/claude/inbox/{id} → 204", "POST /api/entries → 204", "GET (keine Route) → 404"} {
		if !strings.Contains(out, want) {
			t.Errorf("im Protokoll fehlt %q:\n%s", want, out)
		}
	}
	for _, bad := range []string{"GEHEIM", "4711", token, "inhalt-geheim", "enc:v1"} {
		if strings.Contains(out, bad) {
			t.Errorf("im Protokoll steht %q:\n%s", bad, out)
		}
	}
	// Serverfehler mit Meldung; KK_ACCESS_LOG=off lässt nur sie übrig
	buf.Reset()
	t.Setenv("KK_ACCESS_LOG", "off")
	fail := logged(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/kaputt" {
			http.Error(w, "Datenbank gesperrt", http.StatusInternalServerError)
		}
	}))
	call(t, fail, "GET", "/ok", "", nil)
	call(t, fail, "GET", "/kaputt", "", nil)
	if out := buf.String(); strings.Count(out, "\n") != 1 || !strings.Contains(out, "→ 500") || !strings.Contains(out, "Datenbank gesperrt") {
		t.Errorf("Fehlerprotokoll: %q", out)
	}
}
