package main

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// fakeClaude nimmt Anfragen an die Claude API an, merkt sich die letzte und antwortet mit „Antwort“.
func fakeClaude(t *testing.T, last *map[string]any) {
	t.Helper()
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		*last = nil
		json.Unmarshal(body, last)
		w.Header().Set("Content-Type", "application/json")
		io.WriteString(w, `{"id":"msg_1","type":"message","role":"assistant","model":"claude-test","content":[{"type":"text","text":"{\"reply\":\"Antwort\"}"}],
			"stop_reason":"end_turn","usage":{"input_tokens":10,"output_tokens":5,"cache_read_input_tokens":700,"cache_creation_input_tokens":30}}`)
	}))
	t.Cleanup(api.Close)
	t.Setenv("ANTHROPIC_BASE_URL", api.URL)
	t.Setenv("ANTHROPIC_API_KEY", "sk-test")
}

// Die festen Regeln stehen als eigener Block mit cache_control vorn, die Daten der Anfrage dahinter –
// sonst könnte Claude den Anfang nicht zwischenspeichern.
func TestSystemBloecke(t *testing.T) {
	h, token := testServer(t)
	var got map[string]any
	fakeClaude(t, &got)
	blocks := func() []map[string]any {
		t.Helper()
		var list []map[string]any
		raw, _ := json.Marshal(got["system"])
		json.Unmarshal(raw, &list)
		if len(list) == 0 {
			t.Fatalf("keine Systemblöcke in der Anfrage: %v", got)
		}
		return list
	}
	text := func(b map[string]any) string { s, _ := b["text"].(string); return s }
	cached := func(b map[string]any) bool {
		c, _ := b["cache_control"].(map[string]any)
		return c["type"] == "ephemeral"
	}
	msg := []map[string]string{{"role": "user", "content": "Wie war mein Tag?"}}

	// Coach: Regeln fest, Daten der Person dahinter
	var first string
	for i, data := range []string{"Gewicht heute: 81,4 kg", "Gewicht heute: 80,9 kg"} {
		if code, body := call(t, h, "POST", "/api/ai/coach", token, map[string]any{"messages": msg, "context": data, "lang": "de"}); code != 200 {
			t.Fatalf("Coach: Status %d (%s)", code, body)
		}
		b := blocks()
		if len(b) != 2 || !cached(b[0]) || cached(b[1]) || text(b[1]) != data || strings.Contains(text(b[0]), "Gewicht heute") || strings.Contains(text(b[0])+text(b[1]), cacheBreak) {
			t.Fatalf("Coach: Blöcke falsch aufgeteilt: %d Blöcke, zweiter %q", len(b), text(b[len(b)-1]))
		}
		if i == 0 {
			first = text(b[0])
		} else if text(b[0]) != first {
			t.Errorf("der feste Block ändert sich mit den Daten – so greift der Zwischenspeicher nicht")
		}
	}
	if len(first) < 4000 {
		t.Errorf("fester Coach-Block nur %d Zeichen – unter der Mindestlänge zum Zwischenspeichern", len(first))
	}
	// Gesprächsmodus und Kochhilfe: Zusätze stehen hinter den Daten
	call(t, h, "POST", "/api/ai/coach", token, map[string]any{"messages": msg, "context": "Daten", "voice": true})
	if b := blocks(); len(b) != 2 || !strings.HasPrefix(text(b[1]), "Daten") || !strings.Contains(text(b[1]), "GESPRÄCHSMODUS") || text(b[0]) != first {
		t.Errorf("Gesprächsmodus: Zusatz gehört hinter die Daten")
	}
	call(t, h, "POST", "/api/ai/coach", token, map[string]any{"messages": msg, "cook": "Pfannkuchen: 2 Eier"})
	if b := blocks(); len(b) != 2 || !cached(b[0]) || text(b[1]) != "Pfannkuchen: 2 Eier" {
		t.Errorf("Kochhilfe: Rezept gehört in den zweiten Block")
	}
	// Eigener Tag je Lebensmittel nur für Apps, die ihn verstehen – ältere würden Gestriges auf heute buchen
	if strings.Contains(first, "eigenes \"day\"") {
		t.Errorf("ältere App: Regel für eigene Tage darf nicht im Prompt stehen")
	}
	call(t, h, "POST", "/api/ai/coach", token, map[string]any{"messages": msg, "context": "Daten", "itemDays": true})
	if b := blocks(); len(b) != 2 || !strings.Contains(text(b[0]), "eigenes \"day\"") {
		t.Errorf("neue App: Regel für eigene Tage fehlt")
	}
	// Ohne Daten kein leerer zweiter Block (den lehnt die API ab)
	call(t, h, "POST", "/api/ai/coach", token, map[string]any{"messages": msg})
	if b := blocks(); len(b) != 1 || !cached(b[0]) {
		t.Errorf("ohne Daten: %d Blöcke, erwartet 1", len(b))
	}
	// Sprach-Coach: Tonfall, Einheit und Profil kommen von der App und stehen hinter den Regeln
	call(t, h, "POST", "/api/ai/voice", token, map[string]any{"style": "Drill Sergeant", "plan": "Kniebeugen", "profile": "80 kg", "text": "10 mal 60"})
	if b := blocks(); len(b) != 2 || !cached(b[0]) || strings.Contains(text(b[0]), "Drill Sergeant") || !strings.HasPrefix(text(b[1]), "Deine Rolle und dein Tonfall: Drill Sergeant") {
		t.Errorf("Sprach-Coach: Blöcke falsch aufgeteilt")
	}
	// Ganz feste Prompts: ein Block
	call(t, h, "POST", "/api/ai/meal", token, map[string]any{"text": "Ein Apfel", "lang": "de"})
	if b := blocks(); len(b) != 1 || !cached(b[0]) {
		t.Errorf("Mahlzeit: %d Blöcke, erwartet 1 mit cache_control", len(b))
	}
	// Der Verbrauch zählt gelesene und geschriebene Cache-Tokens mit
	var read, write int
	db.QueryRow(`SELECT SUM(cache_read), SUM(cache_write) FROM ai_usage WHERE user_id=?`, uidOf(t, token)).Scan(&read, &write)
	if read < 700 || write < 30 {
		t.Errorf("Verbrauch: cache_read %d, cache_write %d", read, write)
	}
}
