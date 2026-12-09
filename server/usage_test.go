package main

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"testing"
	"time"

	"github.com/anthropics/anthropic-sdk-go/v2"
)

func userCtx(id int64) context.Context { return context.WithValue(context.Background(), ctxKey{}, id) }

func addUsage(user int64, day time.Time, calls int) {
	db.Exec(`INSERT INTO ai_usage(user_id, day, model, calls) VALUES(?,?,?,?)`, user, day.Format("2006-01-02"), "claude-test", calls)
}

func TestTagesgrenze(t *testing.T) {
	h, token := testServer(t)
	other := testUser(t, "Andere")
	u, o := uidOf(t, token), uidOf(t, other)
	t.Setenv("ANTHROPIC_API_KEY", "sk-test") // nur damit die KI als eingerichtet gilt – es geht keine Anfrage hinaus
	t.Setenv("KK_AI_DAILY_LIMIT", "3")
	coach := map[string]any{"messages": []map[string]string{}}

	// Verbrauch von gestern zählt nicht, zwei Aufrufe heute sind noch unter der Grenze
	addUsage(u, time.Now().AddDate(0, 0, -1), 50)
	addUsage(u, time.Now(), 2)
	if code, body := call(t, h, "POST", "/api/ai/coach", token, coach); code != http.StatusBadRequest {
		t.Fatalf("unter der Grenze: Status %d (%s), erwartet 400 (keine Nachricht)", code, body)
	}
	// Laufende Aufrufe zählen mit: einer geht noch, der nächste nicht
	release, err := aiReserve(userCtx(u))
	if err != nil {
		t.Fatalf("dritter Aufruf abgelehnt: %v", err)
	}
	var l limitError
	if _, err := aiReserve(userCtx(u)); !errors.As(err, &l) || int(l) != 3 {
		t.Errorf("vierter gleichzeitiger Aufruf: %v, erwartet Tagesgrenze", err)
	}
	release()
	if release, err = aiReserve(userCtx(u)); err != nil {
		t.Errorf("nach Freigabe wieder abgelehnt: %v", err)
	} else {
		release()
	}

	// Grenze erreicht: 429 mit verständlichem Text, noch bevor die Anfrage gelesen wird – auf allen KI-Wegen
	db.Exec(`UPDATE ai_usage SET calls=3 WHERE user_id=? AND day=?`, u, time.Now().Format("2006-01-02"))
	for _, path := range []string{"photo", "analysis", "plan", "next", "coach", "motivation", "monolog", "voice", "meal", "recipe"} {
		code, body := call(t, h, "POST", "/api/ai/"+path, token, "kein JSON")
		if code != http.StatusTooManyRequests || !strings.Contains(string(body), "Tagesgrenze") || !strings.Contains(string(body), "3 pro Tag") {
			t.Errorf("/api/ai/%s über der Grenze: Status %d (%s), erwartet 429", path, code, body)
		}
	}
	// … und auch dort, wo Claude nur nebenbei gefragt wird (ohne Anfrage nach außen)
	if _, err := askModel(userCtx(u), "claude-test", "", anthropic.BetaOutputConfigEffortLow, nil); !errors.As(err, &l) {
		t.Errorf("askModel über der Grenze: %v, erwartet Tagesgrenze", err)
	}
	// Andere Nutzer und Hintergrundaufgaben (Nutzer 0) sind nicht betroffen
	if code, _ := call(t, h, "POST", "/api/ai/coach", other, coach); code != http.StatusBadRequest {
		t.Errorf("anderer Nutzer: Status %d, erwartet 400", code)
	}
	for _, id := range []int64{o, 0} {
		if release, err := aiReserve(userCtx(id)); err != nil {
			t.Errorf("Nutzer %d abgelehnt: %v", id, err)
		} else {
			release()
		}
	}
	// Die App sieht Stand und Grenze
	if _, body := call(t, h, "GET", "/api/usage", token, nil); !strings.Contains(string(body), `"limit":3`) || !strings.Contains(string(body), `"today":3`) {
		t.Errorf("Verbrauch ohne Stand/Grenze: %s", body)
	}

	// 0 schaltet die Grenze ab, Unsinn fällt auf den Standard zurück
	t.Setenv("KK_AI_DAILY_LIMIT", "0")
	if code, _ := call(t, h, "POST", "/api/ai/coach", token, coach); code != http.StatusBadRequest {
		t.Errorf("Grenze abgeschaltet: Status %d, erwartet 400", code)
	}
	t.Setenv("KK_AI_DAILY_LIMIT", "viel")
	if aiDailyLimit() != 200 {
		t.Errorf("Standardgrenze: %d, erwartet 200", aiDailyLimit())
	}
}

func TestEingabegrenzen(t *testing.T) {
	h, token := testServer(t)
	t.Setenv("ANTHROPIC_API_KEY", "sk-test")
	lang := strings.Repeat("ä", 800) // 1600 Bytes
	for path, body := range map[string]map[string]any{
		"voice":      {"style": lang, "text": "10 Wiederholungen"},
		"plan":       {"wish": strings.Repeat("x", 2001)},
		"next":       {"profile": strings.Repeat("x", 8001)},
		"analysis":   {"local": strings.Repeat("x", 60001)},
		"coach":      {"context": strings.Repeat("x", 120001), "messages": []map[string]string{{"role": "user", "content": "hallo"}}},
		"motivation": {"context": strings.Repeat("x", 120001)},
		"monolog":    {"theme": strings.Repeat("x", 501)},
		"photo":      {"image": strings.Repeat("x", 8<<20+1)},
		"recipe":     {"text": strings.Repeat("x", 20001)},
	} {
		code, out := call(t, h, "POST", "/api/ai/"+path, token, body)
		if code != http.StatusRequestEntityTooLarge && !(path == "recipe" && code == http.StatusBadRequest) {
			t.Errorf("/api/ai/%s mit zu großer Eingabe: Status %d (%s), erwartet 413", path, code, truncate(string(out), 100))
		}
	}
	if code, _ := call(t, h, "POST", "/api/ai/meal", token, map[string]any{"text": strings.Repeat("x", 2001)}); code != http.StatusBadRequest {
		t.Errorf("/api/ai/meal mit zu langem Text: Status %d, erwartet 400", code)
	}
}
