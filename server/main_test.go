package main

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"
)

// testServer: frische Datenbank in einem Temp-Ordner, ein gekoppelter Nutzer. Liefert Handler und Token.
func testServer(t *testing.T) (http.Handler, string) {
	t.Helper()
	path := filepath.Join(t.TempDir(), "test.db")
	t.Setenv("KK_DB", path)
	t.Setenv("KK_PUBLIC_URL", "https://kompass.example.de")
	t.Setenv("ANTHROPIC_API_KEY", "")
	if err := openDB(path); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Close() })
	authMu.Lock()
	authReqs, regTimes = map[string]*authReq{}, nil
	authMu.Unlock()
	return routes(), testUser(t, "Test")
}

// testUser legt einen weiteren Nutzer an und liefert sein Token
func testUser(t *testing.T, name string) string {
	t.Helper()
	code, err := newCode(0, name)
	if err != nil {
		t.Fatal(err)
	}
	token, _, err := pair(code, name, "Testgerät")
	if err != nil {
		t.Fatal(err)
	}
	return token
}

// call schickt eine Anfrage an den Handler; body: nil, string (roh, als Formular) oder JSON-Wert
func call(t *testing.T, h http.Handler, method, path, token string, body any) (int, []byte) {
	t.Helper()
	var rd io.Reader
	ctype := "application/json"
	switch b := body.(type) {
	case nil:
	case string:
		rd, ctype = strings.NewReader(b), "application/x-www-form-urlencoded"
	default:
		j, _ := json.Marshal(b)
		rd = bytes.NewReader(j)
	}
	r := httptest.NewRequest(method, path, rd)
	r.Header.Set("Content-Type", ctype)
	if token != "" {
		r.Header.Set("Authorization", "Bearer "+token)
	}
	w := httptest.NewRecorder()
	h.ServeHTTP(w, r)
	return w.Code, w.Body.Bytes()
}

func uidOf(t *testing.T, token string) (id int64) {
	t.Helper()
	if err := db.QueryRow(`SELECT user_id FROM tokens WHERE hash=?`, hashToken(token)).Scan(&id); err != nil {
		t.Fatal(err)
	}
	return
}
