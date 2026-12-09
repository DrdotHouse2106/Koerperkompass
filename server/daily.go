package main

// Tägliche Aufgaben: aufräumen (Tonspeicher, lesbare Testkopie, abgelaufene Claude-Zugänge) und die Datenbank
// sichern. Läuft einmal beim Start und danach jede Nacht um 3 Uhr (Serverzeit).

import (
	"fmt"
	"log"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"
)

func runDaily() {
	for {
		daily()
		now := time.Now()
		next := time.Date(now.Year(), now.Month(), now.Day(), 3, 0, 0, 0, now.Location())
		if !next.After(now) {
			next = next.AddDate(0, 0, 1)
		}
		time.Sleep(time.Until(next))
	}
}

func daily() {
	pruneDebugDump()
	pruneClaude()
	if n, freed := pruneTTS(time.Now()); n > 0 {
		log.Printf("Tonspeicher: %d Dateien gelöscht (%d MB)", n, freed>>20)
	}
	if file, err := backupDB(time.Now()); err != nil {
		log.Printf("Sicherung fehlgeschlagen: %v", err)
	} else if file != "" {
		log.Printf("Sicherung angelegt: %s", file)
	}
}

func dataDir() string { return filepath.Dir(env("KK_DB", "data/koerperkompass.db")) }

// envInt liest eine nicht negative Zahl aus der Umgebung (sonst der Standard)
func envInt(key string, def int) int {
	if n, err := strconv.Atoi(env(key, "")); err == nil && n >= 0 {
		return n
	}
	return def
}

// pruneTTS räumt den Tonspeicher auf: gesprochene Antworten, die der Server zwischengespeichert hat (Ordner
// „cache“ im Tonordner). Gelöscht wird, was älter ist als KK_TTS_CACHE_DAYS (Standard 14), danach das Älteste,
// bis der Ordner höchstens KK_TTS_CACHE_MB (Standard 300) groß ist. Vorab gerenderte Sätze direkt im Tonordner
// bleiben unberührt. Liefert Anzahl und Größe des Gelöschten.
func pruneTTS(now time.Time) (n int, freed int64) {
	list, err := os.ReadDir(ttsCacheDir())
	if err != nil {
		return
	}
	type wav struct {
		path string
		size int64
		mod  time.Time
	}
	var files []wav
	for _, e := range list {
		if info, err := e.Info(); err == nil && info.Mode().IsRegular() && strings.HasSuffix(e.Name(), ".wav") {
			files = append(files, wav{filepath.Join(ttsCacheDir(), e.Name()), info.Size(), info.ModTime()})
		}
	}
	sort.Slice(files, func(i, j int) bool { return files[i].mod.After(files[j].mod) }) // neueste zuerst
	oldest := now.AddDate(0, 0, -envInt("KK_TTS_CACHE_DAYS", 14))
	budget := int64(envInt("KK_TTS_CACHE_MB", 300)) << 20
	var kept int64
	for _, f := range files {
		if f.mod.After(oldest) && kept+f.size <= budget {
			kept += f.size
		} else if os.Remove(f.path) == nil {
			n, freed = n+1, freed+f.size
		}
	}
	return
}

// backupDB legt einmal am Tag eine Sicherung der Datenbank im Unterordner „backup“ des Datenverzeichnisses an
// (VACUUM INTO: vollständige, in sich stimmige Kopie im laufenden Betrieb) und behält die neuesten
// KK_BACKUP_KEEP (Standard 7, 0 = keine Sicherung). Liefert den Namen einer neu angelegten Datei.
// Die Sicherung enthält dasselbe wie die Datenbank – Einträge und Profile also nur verschlüsselt.
func backupDB(now time.Time) (string, error) {
	keep := envInt("KK_BACKUP_KEEP", 7)
	if keep == 0 {
		return "", nil
	}
	dir := filepath.Join(dataDir(), "backup")
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return "", err
	}
	file, created := filepath.Join(dir, "koerperkompass-"+now.Format("2006-01-02")+".db"), ""
	if _, err := os.Stat(file); err != nil {
		tmp := file + ".tmp"
		os.Remove(tmp) // Rest eines abgebrochenen Laufs
		if _, err := db.Exec(`VACUUM INTO ?`, tmp); err != nil {
			os.Remove(tmp)
			return "", err
		}
		os.Chmod(tmp, 0o600)
		if err := os.Rename(tmp, file); err != nil {
			return "", err
		}
		created = file
	}
	old, _ := filepath.Glob(filepath.Join(dir, "koerperkompass-????-??-??.db"))
	sort.Strings(old) // Datum im Namen: älteste zuerst
	for len(old) > keep {
		if err := os.Remove(old[0]); err != nil {
			return created, fmt.Errorf("alte Sicherung löschen: %w", err)
		}
		old = old[1:]
	}
	return created, nil
}
