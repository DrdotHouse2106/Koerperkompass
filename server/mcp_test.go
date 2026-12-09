package main

import (
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/url"
	"strings"
	"testing"
	"time"
)

const claudeCallback = "https://claude.ai/api/mcp/auth_callback"

func register(t *testing.T, h http.Handler, redirect string) (int, string) {
	t.Helper()
	code, body := call(t, h, "POST", "/oauth/register", "", map[string]any{"client_name": "Claude", "redirect_uris": []string{redirect}})
	var res struct {
		ID string `json:"client_id"`
	}
	json.Unmarshal(body, &res)
	return code, res.ID
}

// authorize ruft die Anmeldeseite auf und liefert den Code zum Bestätigen in der App
func authorize(t *testing.T, h http.Handler, client, redirect, challenge string) (int, string) {
	t.Helper()
	q := url.Values{"client_id": {client}, "redirect_uri": {redirect}, "response_type": {"code"}, "state": {"s1"},
		"code_challenge": {challenge}, "code_challenge_method": {"S256"}}
	status, page := call(t, h, "GET", "/oauth/authorize?"+q.Encode(), "", nil)
	_, rest, _ := strings.Cut(string(page), "claude-connect?req=")
	req, _, _ := strings.Cut(rest, `"`)
	return status, req
}

func TestRedirectPositivliste(t *testing.T) {
	h, _ := testServer(t)
	for _, u := range []string{"https://evil.example/cb", "https://claude.ai.evil.example/api/mcp/auth_callback", "http://claude.ai/api/mcp/auth_callback",
		"https://claude.ai/api/mcp/auth_callback/../x", "https://claude.ai/anders", "https://claude.ai/api/mcp/auth_callback?x=1", "koerperkompass://x", ""} {
		if code, id := register(t, h, u); code != http.StatusBadRequest || id != "" {
			t.Errorf("Registrierung mit %q: Status %d, erwartet 400", u, code)
		}
	}
	for _, u := range []string{claudeCallback, "https://claude.com/api/mcp/auth_callback"} {
		if code, id := register(t, h, u); code != http.StatusCreated || id == "" {
			t.Errorf("Registrierung mit %q: Status %d, erwartet 201", u, code)
		}
	}
	// Eine erlaubte neben einer fremden Adresse genügt nicht
	if code, _ := call(t, h, "POST", "/oauth/register", "", map[string]any{"redirect_uris": []string{claudeCallback, "https://evil.example/cb"}}); code != http.StatusBadRequest {
		t.Errorf("gemischte Adressen: Status %d, erwartet 400", code)
	}
	// Erweiterung per Umgebungsvariable: genau diese Adresse, nichts Ähnliches
	t.Setenv("KK_CLAUDE_REDIRECTS", "http://localhost:8080/callback, https://intern.example/cb")
	if code, _ := register(t, h, "http://localhost:8080/callback"); code != http.StatusCreated {
		t.Errorf("Adresse aus KK_CLAUDE_REDIRECTS: Status %d, erwartet 201", code)
	}
	if code, _ := register(t, h, "http://localhost:8081/callback"); code != http.StatusBadRequest {
		t.Errorf("anderer Port als in KK_CLAUDE_REDIRECTS: Status %d, erwartet 400", code)
	}
	// Eigener Rechner ohne Port (Claude Code): jeder Port, aber nur dieser Host, dieses Schema und dieser Pfad
	t.Setenv("KK_CLAUDE_REDIRECTS", "http://localhost/callback")
	for u, want := range map[string]int{"http://localhost:3118/callback": 201, "http://localhost:51234/callback": 201,
		"http://127.0.0.1:3118/callback": 400, "https://localhost:3118/callback": 400, "http://localhost:3118/anders": 400,
		"http://localhost.evil.example:3118/callback": 400, "http://x@localhost:3118/callback": 400, "http://localhost:3118/callback?x=1": 400} {
		if code, _ := register(t, h, u); code != want {
			t.Errorf("Registrierung mit %q: Status %d, erwartet %d", u, code, want)
		}
	}
}

// Ein vor der Positivliste registrierter Client mit fremder Adresse darf sich nicht mehr anmelden.
func TestAuthorizeAlterClient(t *testing.T) {
	h, _ := testServer(t)
	db.Exec(`INSERT INTO oauth_clients(id, redirects, created) VALUES('alt', '["https://evil.example/cb"]', 1)`)
	if code, req := authorize(t, h, "alt", "https://evil.example/cb", "abc"); code != http.StatusBadRequest || req != "" {
		t.Errorf("alter Client mit fremder Adresse: Status %d, erwartet 400", code)
	}
	// Erlaubter Client, aber andere Rücksprung-Adresse als registriert
	_, id := register(t, h, claudeCallback)
	if code, _ := authorize(t, h, id, "https://claude.com/api/mcp/auth_callback", "abc"); code != http.StatusBadRequest {
		t.Errorf("nicht registrierte Adresse: Status %d, erwartet 400", code)
	}
}

func TestRegistrierungBremse(t *testing.T) {
	h, _ := testServer(t)
	for i := 0; i < 30; i++ {
		if code, _ := register(t, h, claudeCallback); code != http.StatusCreated {
			t.Fatalf("Registrierung %d: Status %d", i, code)
		}
	}
	if code, _ := register(t, h, claudeCallback); code != http.StatusTooManyRequests {
		t.Errorf("31. Registrierung: Status %d, erwartet 429", code)
	}
}

// Ganzer Ablauf: registrieren, anmelden, in der App nachfragen und bestätigen, Token holen, lesen, eintragen, Ablauf.
func TestConnectorAblauf(t *testing.T) {
	h, token := testServer(t)
	other := testUser(t, "Andere")
	_, client := register(t, h, claudeCallback)
	verifier := "ein-geheimer-pruefwert-mit-genug-laenge-0123456789"
	sum := sha256.Sum256([]byte(verifier))
	status, req := authorize(t, h, client, claudeCallback, base64.RawURLEncoding.EncodeToString(sum[:]))
	if status != 200 || len(req) != 8 {
		t.Fatalf("Anmeldeseite: Status %d, Code %q", status, req)
	}

	// Die App erfährt, wer anfragt – nur angemeldet
	if code, _ := call(t, h, "GET", "/api/claude/request?req="+req, "", nil); code != http.StatusUnauthorized {
		t.Errorf("Auskunft ohne Anmeldung: Status %d, erwartet 401", code)
	}
	code, body := call(t, h, "GET", "/api/claude/request?req="+strings.ToLower(req), token, nil)
	var info struct{ Client, Host string }
	json.Unmarshal(body, &info)
	if code != 200 || info.Client != "Claude" || info.Host != "claude.ai" {
		t.Errorf("Auskunft: Status %d, %+v", code, info)
	}
	if code, _ := call(t, h, "GET", "/api/claude/request?req=FFFFFFFF", token, nil); code != http.StatusNotFound {
		t.Errorf("Auskunft zu unbekanntem Code: Status %d, erwartet 404", code)
	}

	// Vor der Bestätigung gibt es weder Weiterleitung noch Token
	_, body = call(t, h, "GET", "/oauth/wait?req="+req, "", nil)
	if strings.Contains(string(body), "redirect") {
		t.Errorf("Weiterleitung vor der Bestätigung: %s", body)
	}

	key := make([]byte, 32)
	for i := range key {
		key[i] = byte(i)
	}
	blob := sealK(key, []byte("Kurzfassung: 1800 kcal"))
	if code, _ := call(t, h, "POST", "/api/claude/approve", token, map[string]string{"req": req, "key": base64.StdEncoding.EncodeToString(key), "blob": blob}); code != http.StatusNoContent {
		t.Fatalf("Bestätigen: Status %d", code)
	}
	// Ein Code lässt sich nur einmal bestätigen (auch nicht von einem anderen Konto übernehmen)
	if code, _ := call(t, h, "POST", "/api/claude/approve", other, map[string]string{"req": req, "key": base64.StdEncoding.EncodeToString(key), "blob": blob}); code != http.StatusNotFound {
		t.Errorf("zweites Bestätigen: Status %d, erwartet 404", code)
	}
	_, body = call(t, h, "GET", "/oauth/wait?req="+req, "", nil)
	var wait struct{ Redirect string }
	json.Unmarshal(body, &wait)
	u, _ := url.Parse(wait.Redirect)
	if u == nil || u.Host != "claude.ai" || u.Query().Get("state") != "s1" || u.Query().Get("code") == "" {
		t.Fatalf("Weiterleitung: %q", wait.Redirect)
	}
	form := func(verifier, redirect string) string {
		return url.Values{"grant_type": {"authorization_code"}, "code": {u.Query().Get("code")}, "code_verifier": {verifier},
			"redirect_uri": {redirect}, "client_id": {client}}.Encode()
	}
	// Falscher Prüfwert (PKCE): kein Token – und der Code ist danach verbraucht
	if code, _ := call(t, h, "POST", "/oauth/token", "", form("falsch", claudeCallback)); code != http.StatusBadRequest {
		t.Errorf("Token mit falschem Prüfwert: Status %d, erwartet 400", code)
	}
	if code, _ := call(t, h, "POST", "/oauth/token", "", form(verifier, claudeCallback)); code != http.StatusBadRequest {
		t.Errorf("verbrauchter Code: Status %d, erwartet 400", code)
	}

	// Zweiter Durchlauf bis zum Token
	_, req = authorize(t, h, client, claudeCallback, base64.RawURLEncoding.EncodeToString(sum[:]))
	call(t, h, "POST", "/api/claude/approve", token, map[string]string{"req": req, "key": base64.StdEncoding.EncodeToString(key), "blob": blob})
	_, body = call(t, h, "GET", "/oauth/wait?req="+req, "", nil)
	json.Unmarshal(body, &wait)
	u, _ = url.Parse(wait.Redirect)
	code, body = call(t, h, "POST", "/oauth/token", "", form(verifier, claudeCallback))
	var tok struct {
		Token   string `json:"access_token"`
		Expires int64  `json:"expires_in"`
	}
	json.Unmarshal(body, &tok)
	if code != 200 || !strings.HasPrefix(tok.Token, "kkc_") || tok.Expires != int64(claudeTokenTTL.Seconds()) {
		t.Fatalf("Token: Status %d, %s", code, body)
	}

	rpc := func(token, name string, args any) (int, string) {
		code, body := call(t, h, "POST", "/mcp", token, map[string]any{"jsonrpc": "2.0", "id": 1, "method": "tools/call",
			"params": map[string]any{"name": name, "arguments": args}})
		return code, string(body)
	}
	if code, body := rpc(tok.Token, "koerperkompass_daten", map[string]any{}); code != 200 || !strings.Contains(body, "1800 kcal") {
		t.Errorf("Daten lesen: Status %d, %s", code, body)
	}
	if code, _ := rpc(tok.Token, "koerperkompass_eintragen", map[string]any{"weight": 80}); code != 200 {
		t.Errorf("Eintragen: Status %d", code)
	}
	_, body = call(t, h, "GET", "/api/claude/inbox", token, nil)
	var inbox []struct{ ID, Blob string }
	json.Unmarshal(body, &inbox)
	if len(inbox) != 1 {
		t.Fatalf("Eingangskorb: %s", body)
	}
	if plain, ok := openK(key, inbox[0].Blob); !ok || !strings.Contains(string(plain), "80") {
		t.Errorf("Eingangskorb nicht mit dem Freigabe-Schlüssel lesbar")
	}
	// Der Eingangskorb eines anderen Kontos bleibt leer
	if _, body := call(t, h, "GET", "/api/claude/inbox", other, nil); strings.TrimSpace(string(body)) != "[]" {
		t.Errorf("fremder Eingangskorb: %s", body)
	}
	// Verändertes Token (anderer Schlüssel hinter derselben Kennung) wird abgelehnt
	if code, _ := rpc(tok.Token[:len(tok.Token)-2]+"AA", "koerperkompass_daten", nil); code != http.StatusUnauthorized {
		t.Errorf("verändertes Token: Status %d, erwartet 401", code)
	}

	// expires_in wird durchgesetzt: kurz vor Ablauf gültig, danach nicht mehr
	db.Exec(`UPDATE claude_tokens SET created=?`, time.Now().Add(-claudeTokenTTL+time.Minute).Unix())
	if code, _ := rpc(tok.Token, "koerperkompass_daten", nil); code != 200 {
		t.Errorf("Token kurz vor Ablauf: Status %d, erwartet 200", code)
	}
	db.Exec(`UPDATE claude_tokens SET created=?`, time.Now().Add(-claudeTokenTTL-time.Minute).Unix())
	if code, _ := rpc(tok.Token, "koerperkompass_daten", nil); code != http.StatusUnauthorized {
		t.Errorf("abgelaufenes Token: Status %d, erwartet 401", code)
	}
	pruneClaude()
	var n int
	db.QueryRow(`SELECT COUNT(*) FROM claude_tokens`).Scan(&n)
	if n != 0 {
		t.Errorf("abgelaufene Tokens nicht gelöscht: %d", n)
	}
}

// Eine neue Verbindung ersetzt die alte: das frühere Token gilt nicht mehr.
func TestNeuesTokenErsetztAltes(t *testing.T) {
	h, token := testServer(t)
	_, client := register(t, h, claudeCallback)
	key := base64.StdEncoding.EncodeToString(make([]byte, 32))
	var tokens []string
	for i := 0; i < 2; i++ {
		verifier := "pruefwert-" + strings.Repeat("x", 40)
		sum := sha256.Sum256([]byte(verifier))
		_, req := authorize(t, h, client, claudeCallback, base64.RawURLEncoding.EncodeToString(sum[:]))
		call(t, h, "POST", "/api/claude/approve", token, map[string]string{"req": req, "key": key, "blob": "x"})
		_, body := call(t, h, "GET", "/oauth/wait?req="+req, "", nil)
		var wait struct{ Redirect string }
		json.Unmarshal(body, &wait)
		u, _ := url.Parse(wait.Redirect)
		_, body = call(t, h, "POST", "/oauth/token", "", url.Values{"grant_type": {"authorization_code"}, "code": {u.Query().Get("code")},
			"code_verifier": {verifier}, "redirect_uri": {claudeCallback}}.Encode())
		var tok struct {
			Token string `json:"access_token"`
		}
		json.Unmarshal(body, &tok)
		tokens = append(tokens, tok.Token)
	}
	list := map[string]any{"jsonrpc": "2.0", "id": 1, "method": "tools/list"}
	if code, _ := call(t, h, "POST", "/mcp", tokens[0], list); code != http.StatusUnauthorized {
		t.Errorf("altes Token: Status %d, erwartet 401", code)
	}
	if code, _ := call(t, h, "POST", "/mcp", tokens[1], list); code != 200 {
		t.Errorf("neues Token: Status %d, erwartet 200", code)
	}
}

// Eine abgelaufene Anfrage (15 Minuten) lässt sich nicht mehr bestätigen.
func TestAnfrageLaeuftAb(t *testing.T) {
	h, token := testServer(t)
	_, client := register(t, h, claudeCallback)
	_, req := authorize(t, h, client, claudeCallback, "abc")
	authMu.Lock()
	authReqs[req].created = time.Now().Add(-16 * time.Minute)
	authMu.Unlock()
	if code, _ := call(t, h, "POST", "/api/claude/approve", token, map[string]string{"req": req, "key": base64.StdEncoding.EncodeToString(make([]byte, 32)), "blob": "x"}); code != http.StatusNotFound {
		t.Errorf("abgelaufene Anfrage bestätigt: Status %d, erwartet 404", code)
	}
}
