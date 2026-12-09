package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
	"testing"
	"time"
)

func sealed(s string) json.RawMessage { return json.RawMessage(`"enc:v1:` + s + `"`) }

func entry(id string) Entry {
	return Entry{ID: id, Module: "water", Date: "2026-12-08", Data: sealed(id), Updated: 1000}
}

func maxRev(t *testing.T) (rev int64) {
	t.Helper()
	if err := db.QueryRow(`SELECT COALESCE(MAX(rev), 0) FROM entries`).Scan(&rev); err != nil {
		t.Fatal(err)
	}
	return
}

func counter(t *testing.T) (v int64) {
	t.Helper()
	if err := db.QueryRow(`SELECT value FROM meta WHERE key='rev'`).Scan(&v); err != nil {
		t.Fatal(err)
	}
	return
}

// page holt eine Seite über die Schnittstelle
func page1(t *testing.T, h http.Handler, token string, since int64, limit int) (es []Entry, more bool, next int64) {
	t.Helper()
	code, body := call(t, h, "GET", fmt.Sprintf("/api/entries?since=%d&limit=%d", since, limit), token, nil)
	var res struct {
		Entries []Entry `json:"entries"`
		More    bool    `json:"more"`
		Next    int64   `json:"next"`
	}
	if code != 200 || json.Unmarshal(body, &res) != nil || res.Entries == nil {
		t.Fatalf("Seite: Status %d, %s", code, truncate(string(body), 200))
	}
	return res.Entries, res.More, res.Next
}

func TestRevZaehler(t *testing.T) {
	h, token := testServer(t)
	other := testUser(t, "Andere")
	u := uidOf(t, token)

	// Fortlaufend, auch über mehrere Schreibvorgänge und Nutzer hinweg – unabhängig von der Uhr
	start := counter(t)
	if code, _ := call(t, h, "POST", "/api/entries", token, []Entry{entry("a"), entry("b")}); code != http.StatusNoContent {
		t.Fatalf("Schreiben: Status %d", code)
	}
	call(t, h, "POST", "/api/entries", other, []Entry{entry("fremd")})
	call(t, h, "POST", "/api/entries", token, []Entry{entry("c")})
	var got []string
	rows, _ := db.Query(`SELECT id, rev FROM entries ORDER BY rev`)
	for rows.Next() {
		var id string
		var rev int64
		rows.Scan(&id, &rev)
		got = append(got, fmt.Sprintf("%s=%d", id, rev-start))
	}
	rows.Close()
	if s := strings.Join(got, " "); s != "a=1 b=2 fremd=3 c=4" {
		t.Errorf("Zählerstände: %s, erwartet a=1 b=2 fremd=3 c=4", s)
	}

	// Ein älterer Stand überschreibt weder Inhalt noch rev; ein neuerer bekommt ein neues, höheres rev
	old := entry("a")
	old.Updated = 500
	call(t, h, "POST", "/api/entries", token, []Entry{old})
	var rev int64
	db.QueryRow(`SELECT rev FROM entries WHERE user_id=? AND id='a'`, u).Scan(&rev)
	if rev != start+1 {
		t.Errorf("älterer Stand hat rev geändert: %d", rev-start)
	}
	newer := entry("a")
	newer.Updated = 2000
	call(t, h, "POST", "/api/entries", token, []Entry{newer})
	db.QueryRow(`SELECT rev FROM entries WHERE user_id=? AND id='a'`, u).Scan(&rev)
	if rev <= start+4 {
		t.Errorf("neuerer Stand ohne höheres rev: %d", rev-start)
	}

	// Ein Gerät mit gemerktem Stand bekommt genau das Neue
	last := maxRev(t)
	call(t, h, "POST", "/api/entries", token, []Entry{entry("d")})
	if es, _, _ := page1(t, h, token, last, 100); len(es) != 1 || es[0].ID != "d" {
		t.Errorf("seit letztem Stand: %+v, erwartet nur d", es)
	}

	// „Nur auf dem iPhone“ löscht die Einträge – der Zähler läuft trotzdem weiter, nichts beginnt von vorn
	last = maxRev(t)
	call(t, h, "DELETE", "/api/data", token, nil)
	db.Exec(`DELETE FROM entries`)
	if err := migrateRev(); err != nil {
		t.Fatal(err)
	}
	call(t, h, "POST", "/api/entries", token, []Entry{entry("e")})
	if es, _, _ := page1(t, h, token, last, 100); len(es) != 1 || es[0].ID != "e" || es[0].Rev <= last {
		t.Errorf("nach dem Löschen: %+v, erwartet e mit rev über %d", es, last)
	}
}

// Umstellung einer alten Datenbank: rev war die Wanduhr in Nanosekunden. Alte Stände bleiben gültig,
// neue Einträge liegen darüber – auch wenn die Uhr des alten Servers vorging.
func TestRevMigration(t *testing.T) {
	h, token := testServer(t)
	u := uidOf(t, token)
	future := time.Now().Add(48 * time.Hour).UnixNano() // Uhr ging zwei Tage vor
	db.Exec(`DROP TABLE meta`)
	for i, id := range []string{"alt1", "alt2", "alt3"} {
		db.Exec(`INSERT INTO entries(user_id, id, module, date, data, updated, deleted, rev) VALUES(?,?,?,?,?,?,0,?)`,
			u, id, "water", "2026-11-01", `"enc:v1:x"`, 1000, future+int64(i))
	}
	path := os.Getenv("KK_DB")
	db.Close()
	if err := openDB(path); err != nil { // Start der neuen Version
		t.Fatal(err)
	}
	if c := counter(t); c != future+2 {
		t.Fatalf("Zähler nach Umstellung: %d, erwartet höchstes altes rev %d", c, future+2)
	}
	// Alte Einträge unverändert
	var n int
	db.QueryRow(`SELECT COUNT(*) FROM entries WHERE user_id=? AND rev BETWEEN ? AND ?`, u, future, future+2).Scan(&n)
	if n != 3 {
		t.Errorf("alte Einträge verändert: %d von 3", n)
	}
	// Gerät A kennt alles Alte (Stand future+2), Gerät B nur die ersten zwei (future+1), Gerät C nichts
	call(t, h, "POST", "/api/entries", token, []Entry{entry("neu")})
	for since, want := range map[int64]string{future + 2: "neu", future + 1: "alt3 neu", 0: "alt1 alt2 alt3 neu"} {
		es, _, _ := page1(t, h, token, since, 100)
		var ids []string
		for _, e := range es {
			ids = append(ids, e.ID)
		}
		if strings.Join(ids, " ") != want {
			t.Errorf("seit %d: %v, erwartet %s", since, ids, want)
		}
	}
	// Erneuter Start setzt nichts zurück; hat zwischendurch eine alte Version geschrieben (rev = Uhr), zieht der Zähler nach
	before := counter(t)
	db.Exec(`INSERT INTO entries(user_id, id, module, date, data, updated, deleted, rev) VALUES(?,?,?,?,?,?,0,?)`,
		u, "zwischendurch", "water", "2026-11-02", `"enc:v1:x"`, 1000, before+1000)
	db.Close()
	if err := openDB(path); err != nil {
		t.Fatal(err)
	}
	if c := counter(t); c != before+1000 {
		t.Errorf("Zähler nach erneutem Start: %d, erwartet %d", c-before, 1000)
	}
	call(t, h, "POST", "/api/entries", token, []Entry{entry("danach")})
	if m := maxRev(t); m != before+1001 {
		t.Errorf("rev nach erneutem Start: +%d, erwartet +1001", m-before)
	}
}

func TestAbholenInSeiten(t *testing.T) {
	h, token := testServer(t)
	other := testUser(t, "Andere")
	var es []Entry
	for i := 0; i < 250; i++ {
		e := entry(fmt.Sprintf("e%03d", i))
		e.Deleted = i%50 == 7 // gelöschte gehören dazu
		es = append(es, e)
	}
	call(t, h, "POST", "/api/entries", token, es[:120])
	call(t, h, "POST", "/api/entries", other, []Entry{entry("fremd")})
	call(t, h, "POST", "/api/entries", token, es[120:])

	// Seitenweise: jede Seite höchstens limit, lückenlos, in Reihenfolge, nichts doppelt, nichts Fremdes
	var ids []string
	var since, lastRev int64
	pages := 0
	for {
		got, more, next := page1(t, h, token, since, 100)
		pages++
		if len(got) > 100 {
			t.Fatalf("Seite mit %d Einträgen", len(got))
		}
		for _, e := range got {
			if e.Rev <= lastRev {
				t.Fatalf("rev nicht aufsteigend: %d nach %d", e.Rev, lastRev)
			}
			lastRev = e.Rev
			ids = append(ids, e.ID)
		}
		if len(got) > 0 && next != lastRev {
			t.Fatalf("next %d, erwartet rev des letzten Eintrags %d", next, lastRev)
		}
		if !more {
			break
		}
		since = next
	}
	if pages != 3 || len(ids) != 250 || ids[0] != "e000" || ids[249] != "e249" {
		t.Errorf("%d Seiten, %d Einträge (%v …)", pages, len(ids), ids[:min(3, len(ids))])
	}
	// Am Ende: leere Seite, next bleibt beim übergebenen Stand
	if got, more, next := page1(t, h, token, lastRev, 100); len(got) != 0 || more || next != lastRev {
		t.Errorf("leere Seite: %d Einträge, more %v, next %d", len(got), more, next)
	}
	// Genau limit Einträge übrig: kein „more“
	if got, more, _ := page1(t, h, token, 0, 250); len(got) != 250 || more {
		t.Errorf("limit = Anzahl: %d Einträge, more %v", len(got), more)
	}
	if got, more, _ := page1(t, h, token, 0, 249); len(got) != 249 || !more {
		t.Errorf("limit = Anzahl - 1: %d Einträge, more %v", len(got), more)
	}
	// limit über 1000 wird gekappt, Unsinn abgelehnt
	if got, _, _ := page1(t, h, token, 0, 5000); len(got) != 250 {
		t.Errorf("großes limit: %d Einträge", len(got))
	}
	for _, l := range []string{"0", "-5", "abc"} {
		if code, _ := call(t, h, "GET", "/api/entries?since=0&limit="+l, token, nil); code != http.StatusBadRequest {
			t.Errorf("limit=%s: Status %d, erwartet 400", l, code)
		}
	}

	// Ältere App-Versionen ohne limit: weiterhin alles als Liste
	code, body := call(t, h, "GET", "/api/entries?since=0", token, nil)
	var all []Entry
	if code != 200 || json.Unmarshal(body, &all) != nil || len(all) != 250 || all[0].ID != "e000" || all[0].Rev == 0 {
		t.Errorf("ohne limit: Status %d, %d Einträge", code, len(all))
	}
	_, body = call(t, h, "GET", fmt.Sprintf("/api/entries?since=%d", lastRev), token, nil)
	if strings.TrimSpace(string(body)) != "[]" {
		t.Errorf("ohne limit, nichts Neues: %s", truncate(string(body), 50))
	}
}

// Große Einträge (Rezeptfotos): eine Seite bleibt bei rund 4 MB, ein einzelner größerer Eintrag kommt trotzdem an.
func TestSeitenNachGroesse(t *testing.T) {
	h, token := testServer(t)
	big := strings.Repeat("A", 1500<<10)
	for i := 0; i < 5; i++ {
		e := entry(fmt.Sprintf("foto%d", i))
		e.Data = sealed(big)
		call(t, h, "POST", "/api/entries", token, []Entry{e})
	}
	huge := entry("riesig")
	huge.Data = sealed(strings.Repeat("B", 5<<20))
	call(t, h, "POST", "/api/entries", token, []Entry{huge, entry("klein")})

	var sizes []int
	var since int64
	for {
		got, more, next := page1(t, h, token, since, 200)
		sizes = append(sizes, len(got))
		if !more {
			break
		}
		since = next
	}
	// je 1,5 MB: foto0+foto1 · foto2+foto3 · foto4 (der 5-MB-Eintrag passt nicht mehr dazu) · riesig allein · klein
	if fmt.Sprint(sizes) != "[2 2 1 1 1]" {
		t.Errorf("Seitengrößen %v, erwartet [2 2 1 1 1]", sizes)
	}
}

func TestTresorNichtUeberschreiben(t *testing.T) {
	h, token := testServer(t)
	box := func(rsalt, rwrapped, wrapped string) map[string]any {
		return map[string]any{"v": 1, "rounds": 600000, "salt": "c2FsdA==", "wrapped": wrapped, "rsalt": rsalt, "rwrapped": rwrapped}
	}
	stored := func() string {
		_, body := call(t, h, "GET", "/api/vault", token, nil)
		return string(body)
	}
	// Unvollständiges wird abgelehnt
	for _, bad := range []any{map[string]any{}, box("", "x", ""), box("x", "", ""), map[string]any{"rounds": 1000, "rsalt": "a", "rwrapped": "b"}, "text", []int{1}} {
		if code, _ := call(t, h, "PUT", "/api/vault", token, bad); code != http.StatusBadRequest {
			t.Errorf("unvollständiger Tresor %v: Status %d, erwartet 400", bad, code)
		}
	}
	if stored() != "{}" {
		t.Fatalf("Tresor trotz Ablehnung gespeichert: %s", stored())
	}
	if code, _ := call(t, h, "PUT", "/api/vault", token, box("r1", "w1", "")); code != http.StatusNoContent {
		t.Fatalf("erster Tresor: Status %d", code)
	}
	// Leeres Konto: ein neuer Tresor darf den alten ersetzen (z. B. nach abgebrochenem Einrichten)
	if code, _ := call(t, h, "PUT", "/api/vault", token, box("r2", "w2", "")); code != http.StatusNoContent {
		t.Errorf("neuer Tresor bei leerem Konto: Status %d, erwartet 204", code)
	}
	// Mit Daten: Passwortwechsel (gleicher Datenschlüssel) geht, ein anderer Datenschlüssel nicht
	call(t, h, "POST", "/api/entries", token, []Entry{entry("a")})
	if code, _ := call(t, h, "PUT", "/api/vault", token, box("r2", "w2", "neues-passwort")); code != http.StatusNoContent {
		t.Errorf("Passwortwechsel: Status %d, erwartet 204", code)
	}
	before := stored()
	code, body := call(t, h, "PUT", "/api/vault", token, box("r3", "w3", ""))
	if code != http.StatusConflict || !strings.Contains(string(body), "Wiederherstellungsschlüssel") {
		t.Errorf("anderer Tresor über vorhandene Daten: Status %d (%s), erwartet 409", code, body)
	}
	if stored() != before || !strings.Contains(before, "neues-passwort") {
		t.Errorf("Tresor wurde überschrieben: %s", stored())
	}
	// Auch ein Profil allein schützt
	del := entry("a")
	del.Deleted, del.Updated = true, 5000
	call(t, h, "POST", "/api/entries", token, []Entry{del})
	call(t, h, "PUT", "/api/profile", token, map[string]string{"enc": "enc:v1:profil"})
	if code, _ := call(t, h, "PUT", "/api/vault", token, box("r3", "w3", "")); code != http.StatusConflict {
		t.Errorf("anderer Tresor über vorhandenes Profil: Status %d, erwartet 409", code)
	}
	// Nach „alles löschen“ (nur gelöschte Einträge, leeres Profil) ist der Weg wieder frei
	call(t, h, "DELETE", "/api/data", token, nil)
	if code, _ := call(t, h, "PUT", "/api/vault", token, box("r3", "w3", "")); code != http.StatusNoContent {
		t.Errorf("neuer Tresor nach dem Löschen: Status %d, erwartet 204", code)
	}
	// Ein anderes Konto ist davon unberührt
	other := testUser(t, "Andere")
	if _, body := call(t, h, "GET", "/api/vault", other, nil); string(body) != "{}" {
		t.Errorf("fremder Tresor sichtbar: %s", body)
	}
}

func TestStatusApiVersion(t *testing.T) {
	h, _ := testServer(t)
	_, body := call(t, h, "GET", "/api/status", "", nil)
	var s struct {
		Name string
		API  int
	}
	if json.Unmarshal(body, &s) != nil || s.Name != "koerperkompass" || s.API != 2 {
		t.Errorf("Status: %s", body)
	}
}

// Klartext wird weiterhin abgelehnt (422) – und verbraucht keine Zählerstände
func TestNurVerschluesselt(t *testing.T) {
	h, token := testServer(t)
	start := counter(t)
	plain := Entry{ID: "x", Module: "water", Date: "2026-12-08", Data: json.RawMessage(`{"ml":250}`), Updated: 1}
	if code, _ := call(t, h, "POST", "/api/entries", token, []Entry{entry("a"), plain}); code != http.StatusUnprocessableEntity {
		t.Errorf("Klartext: Status %d, erwartet 422", code)
	}
	if counter(t) != start || maxRev(t) != 0 {
		t.Errorf("abgelehnte Anfrage hat geschrieben")
	}
}
