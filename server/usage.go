package main

// KI-Verbrauch: zählt pro Nutzer, Tag und Modell die Tokens jeder Claude-Anfrage (aus der Antwort von Anthropic)
// und schätzt die Kosten. Grundlage, um später Preise oder Guthaben festzulegen. Hintergrundaufgaben
// (z. B. Übersetzung der Übungen) zählen unter Nutzer 0.

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/anthropics/anthropic-sdk-go/v2"
)

// Listenpreise in US-Dollar pro Million Tokens (Stand 11/2026): Eingabe, Ausgabe, Cache lesen, Cache schreiben
var prices = map[string][4]float64{
	"opus":   {4, 20, 0.20, 5},
	"sonnet": {2, 10, 0.10, 2.5},
	"haiku":  {0.10, 0.50, 0.01, 0.125},
	"fable":  {8, 40, 0.20, 10},
}

func migrateUsage() {
	db.Exec(`CREATE TABLE IF NOT EXISTS ai_usage (user_id INTEGER NOT NULL, day TEXT NOT NULL, model TEXT NOT NULL,
		calls INTEGER NOT NULL DEFAULT 0, input INTEGER NOT NULL DEFAULT 0, output INTEGER NOT NULL DEFAULT 0,
		cache_read INTEGER NOT NULL DEFAULT 0, cache_write INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (user_id, day, model))`)
}

func recordUsage(ctx context.Context, model string, u anthropic.BetaUsage) {
	user, _ := ctx.Value(ctxKey{}).(int64)
	db.Exec(`INSERT INTO ai_usage(user_id, day, model, calls, input, output, cache_read, cache_write) VALUES(?,?,?,1,?,?,?,?)
		ON CONFLICT(user_id, day, model) DO UPDATE SET calls=calls+1, input=input+excluded.input, output=output+excluded.output,
		cache_read=cache_read+excluded.cache_read, cache_write=cache_write+excluded.cache_write`,
		user, time.Now().Format("2006-01-02"), model, u.InputTokens, u.OutputTokens, u.CacheReadInputTokens, u.CacheCreationInputTokens)
}

// Kostenbremse: höchstens KK_AI_DAILY_LIMIT Claude-Aufrufe je Nutzer und Tag (Standard 200, 0 = unbegrenzt).
// Gezählt wird, was ai_usage für heute verbucht hat, dazu die gerade laufenden Aufrufe – so hilft auch
// gleichzeitiges Anfragen nicht über die Grenze. Hintergrundaufgaben (Nutzer 0) sind ausgenommen.
var (
	aiMu      sync.Mutex
	aiRunning = map[int64]int{}
)

// limitError: Tagesgrenze erreicht (der Wert ist die Grenze) – wird als 429 gemeldet
type limitError int

func (e limitError) Error() string {
	return fmt.Sprintf("Tagesgrenze für KI-Anfragen erreicht (%d pro Tag) – morgen geht es weiter.", int(e))
}

func aiDailyLimit() int {
	n, err := strconv.Atoi(env("KK_AI_DAILY_LIMIT", "200"))
	if err != nil || n < 0 {
		return 200
	}
	return n
}

// aiToday: heute verbuchte Aufrufe des Nutzers
func aiToday(user int64) (n int) {
	db.QueryRow(`SELECT COALESCE(SUM(calls), 0) FROM ai_usage WHERE user_id=? AND day=?`, user, time.Now().Format("2006-01-02")).Scan(&n)
	return
}

// aiReserve prüft die Tagesgrenze und merkt einen Aufruf vor; release gibt ihn nach dem Aufruf wieder frei
// (verbucht wird er dann über recordUsage).
func aiReserve(ctx context.Context) (release func(), err error) {
	user, _ := ctx.Value(ctxKey{}).(int64)
	limit := aiDailyLimit()
	if user == 0 || limit == 0 {
		return func() {}, nil
	}
	aiMu.Lock()
	defer aiMu.Unlock()
	if aiToday(user)+aiRunning[user] >= limit {
		return nil, limitError(limit)
	}
	aiRunning[user]++
	return func() {
		aiMu.Lock()
		if aiRunning[user]--; aiRunning[user] <= 0 {
			delete(aiRunning, user)
		}
		aiMu.Unlock()
	}, nil
}

// aiGate lehnt KI-Aufrufe über der Tagesgrenze ab, bevor die Anfrage (z. B. Fotos) gelesen wird.
func aiGate(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if limit := aiDailyLimit(); limit > 0 && aiToday(uid(r)) >= limit {
			aiFail(w, limitError(limit))
			return
		}
		next(w, r)
	}
}

// aiFail meldet einen Fehler eines KI-Aufrufs: 429 bei erreichter Tagesgrenze, sonst 502
func aiFail(w http.ResponseWriter, err error) {
	code := http.StatusBadGateway
	var l limitError
	if errors.As(err, &l) {
		code = http.StatusTooManyRequests
	}
	http.Error(w, err.Error(), code)
}

// lim: eine Texteingabe mit ihrer Größengrenze in Bytes
type lim struct {
	name, value string
	max         int
}

// tooLong meldet 413, wenn eine Eingabe für einen KI-Aufruf ihre Grenze überschreitet. Die Grenzen sind
// großzügig (die App bleibt weit darunter) und deckeln nur, was ein einzelner Aufruf kosten kann.
func tooLong(w http.ResponseWriter, ls ...lim) bool {
	for _, l := range ls {
		if len(l.value) > l.max {
			http.Error(w, fmt.Sprintf("Eingabe zu lang: %s (höchstens %d Zeichen)", l.name, l.max), http.StatusRequestEntityTooLarge)
			return true
		}
	}
	return false
}

// cost schätzt die Kosten in US-Dollar
func cost(model string, in, out, cr, cw int64) float64 {
	p := prices["opus"]
	for k, v := range prices {
		if strings.Contains(model, k) {
			p = v
		}
	}
	return (float64(in)*p[0] + float64(out)*p[1] + float64(cr)*p[2] + float64(cw)*p[3]) / 1e6
}

// GET /api/usage?days=30 → eigener Verbrauch pro Tag und Modell, Summe und geschätzte Kosten (USD),
// dazu die heutigen Aufrufe und die Tagesgrenze
func getUsage(w http.ResponseWriter, r *http.Request) {
	days, _ := strconv.Atoi(r.URL.Query().Get("days"))
	if days <= 0 || days > 366 {
		days = 30
	}
	since := time.Now().AddDate(0, 0, -days+1).Format("2006-01-02")
	rows, err := db.Query(`SELECT day, model, calls, input, output, cache_read, cache_write FROM ai_usage WHERE user_id=? AND day>=? ORDER BY day DESC, model`, uid(r), since)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	defer rows.Close()
	list := []map[string]any{}
	var calls, tokens int64
	var usd float64
	for rows.Next() {
		var day, model string
		var c, in, out, cr, cw int64
		rows.Scan(&day, &model, &c, &in, &out, &cr, &cw)
		k := cost(model, in, out, cr, cw)
		calls, tokens, usd = calls+c, tokens+in+out+cr+cw, usd+k
		list = append(list, map[string]any{"day": day, "model": model, "calls": c, "input": in, "output": out, "cacheRead": cr, "cacheWrite": cw, "usd": k})
	}
	writeJSON(w, map[string]any{"days": days, "calls": calls, "tokens": tokens, "usd": usd, "rows": list,
		"today": aiToday(uid(r)), "limit": aiDailyLimit()}) // limit 0 = keine Tagesgrenze
}
