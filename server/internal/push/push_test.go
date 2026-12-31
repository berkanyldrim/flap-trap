package push

import (
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"io"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

var note = Message{Title: "Arkadaşın geldi!", Body: "Can odanda.", Room: "ABC234", Life: 10 * time.Minute}

func file(t *testing.T, key any) []byte {
	t.Helper()
	b, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	return pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: b})
}

// split gives the claims of a token, the hash that was signed and the signature.
func split(t *testing.T, jwt string) (claims obj, sum [32]byte, sig []byte) {
	t.Helper()
	p := strings.Split(jwt, ".")
	if len(p) != 3 {
		t.Fatalf("not a token: %q", jwt)
	}
	b, _ := base64.RawURLEncoding.DecodeString(p[1])
	json.Unmarshal(b, &claims)
	sig, _ = base64.RawURLEncoding.DecodeString(p[2])
	return claims, sha256.Sum256([]byte(p[0] + "." + p[1])), sig
}

func TestFCM(t *testing.T) {
	key, _ := rsa.GenerateKey(rand.Reader, 2048)
	signIns, answer, status := 0, `{"name":"1"}`, 200
	var sent obj
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/token" {
			signIns++
			claims, sum, sig := split(t, r.FormValue("assertion"))
			if err := rsa.VerifyPKCS1v15(&key.PublicKey, crypto.SHA256, sum[:], sig); err != nil || claims["iss"] != "bot@x" {
				t.Errorf("assertion %v: %v", claims, err)
			}
			io.WriteString(w, `{"access_token":"abc","expires_in":3600}`)
			return
		}
		if r.URL.Path != "/v1/projects/flap/messages:send" || r.Header.Get("Authorization") != "Bearer abc" {
			t.Errorf("%s with %q", r.URL.Path, r.Header.Get("Authorization"))
		}
		json.NewDecoder(r.Body).Decode(&sent)
		w.WriteHeader(status)
		io.WriteString(w, answer)
	}))
	defer srv.Close()
	account, _ := json.Marshal(obj{"project_id": "flap", "client_email": "bot@x", "private_key": string(file(t, key)), "token_uri": srv.URL + "/token"})
	f, err := NewFCM(account)
	if err != nil {
		t.Fatal(err)
	}
	f.base = srv.URL
	for range 2 {
		if err := f.Send(context.Background(), "phone", note); err != nil {
			t.Fatal(err)
		}
	}
	m := sent["message"].(obj)
	if signIns != 1 || m["token"] != "phone" || m["data"].(obj)["room"] != "ABC234" || m["android"].(obj)["ttl"] != "600s" {
		t.Fatalf("%d sign-ins, sent %v", signIns, sent)
	}
	status, answer = 404, `{"error":{"details":[{"errorCode":"UNREGISTERED"}]}}`
	if err := f.Send(context.Background(), "phone", note); !errors.Is(err, ErrGone) {
		t.Fatalf("a phone without the game: %v", err)
	}
	status, answer = 503, `{}`
	if err := f.Send(context.Background(), "phone", note); err == nil || errors.Is(err, ErrGone) {
		t.Fatalf("Firebase is down: %v", err)
	}
}

func TestAPNs(t *testing.T) {
	key, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	answer, status := "", 200
	var tokens []string
	var sent obj
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		jwt := strings.TrimPrefix(r.Header.Get("Authorization"), "bearer ")
		tokens = append(tokens, jwt)
		claims, sum, sig := split(t, jwt)
		if len(sig) != 64 || !ecdsa.Verify(&key.PublicKey, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:])) || claims["iss"] != "TEAM" {
			t.Errorf("token %v", claims)
		}
		if r.URL.Path != "/3/device/ab12" || r.Header.Get("apns-topic") != "com.x.flap" || r.Header.Get("apns-push-type") != "alert" {
			t.Errorf("%s %v", r.URL.Path, r.Header)
		}
		json.NewDecoder(r.Body).Decode(&sent)
		w.WriteHeader(status)
		io.WriteString(w, answer)
	}))
	defer srv.Close()
	a, err := NewAPNs(file(t, key), "KEY", "TEAM.com.x.flap")
	if err != nil {
		t.Fatal(err)
	}
	a.base = srv.URL
	for range 2 {
		if err := a.Send(context.Background(), "ab12", note); err != nil {
			t.Fatal(err)
		}
	}
	if tokens[0] != tokens[1] || sent["room"] != "ABC234" {
		t.Fatalf("a new token every time, or a wrong notice: %v", sent)
	}
	for _, gone := range []struct {
		status int
		answer string
	}{{410, `{"reason":"Unregistered"}`}, {400, `{"reason":"BadDeviceToken"}`}} {
		status, answer = gone.status, gone.answer
		if err := a.Send(context.Background(), "ab12", note); !errors.Is(err, ErrGone) {
			t.Fatalf("%s: %v", answer, err)
		}
	}
	status, answer = 403, `{"reason":"InvalidProviderToken"}`
	if err := a.Send(context.Background(), "ab12", note); err == nil || errors.Is(err, ErrGone) {
		t.Fatalf("our own key is wrong: %v", err)
	}
	if _, err := NewAPNs(file(t, key), "KEY", ""); err == nil {
		t.Fatal("no app")
	}
}
