package admob

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

// googleKeys serves key as Google publishes its verifier keys, counting
// the fetches.
func googleKeys(t *testing.T, id int64, key *ecdsa.PrivateKey) (*httptest.Server, *atomic.Int32) {
	t.Helper()
	der, err := x509.MarshalPKIXPublicKey(&key.PublicKey)
	if err != nil {
		t.Fatal(err)
	}
	pemKey := string(pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: der}))
	var fetches atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		fetches.Add(1)
		_ = json.NewEncoder(w).Encode(map[string]any{"keys": []map[string]any{{"keyId": id, "pem": pemKey}}})
	}))
	t.Cleanup(srv.Close)
	return srv, &fetches
}

func sign(t *testing.T, key *ecdsa.PrivateKey, message string) string {
	t.Helper()
	digest := sha256.Sum256([]byte(message))
	sig, err := ecdsa.SignASN1(rand.Reader, key, digest[:])
	if err != nil {
		t.Fatal(err)
	}
	return base64.RawURLEncoding.EncodeToString(sig)
}

func TestVerifyAcceptsGooglesSignatureOnly(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	srv, fetches := googleKeys(t, 1234, key)
	v := NewVerifier(srv.URL)
	now := time.Date(2026, 11, 9, 12, 0, 0, 0, time.UTC)
	v.now = func() time.Time { return now }
	ctx := context.Background()

	message := "ad_network=5450213213286189855&ad_unit=1234567890&custom_data=0a1b2c3d-0000-4000-8000-000000000001" +
		"&reward_amount=1&reward_item=Boost&timestamp=1700000000000&transaction_id=abc123&user_id=42"
	query := message + "&signature=" + sign(t, key, message) + "&key_id=1234"
	r, err := v.Verify(ctx, query)
	if err != nil {
		t.Fatal(err)
	}
	if r.UserID != "42" || r.TransactionID != "abc123" || r.AdUnit != "1234567890" {
		t.Errorf("reward = %+v", r)
	}
	// The keys are kept, not fetched for every callback.
	if _, err := v.Verify(ctx, query); err != nil {
		t.Fatal(err)
	}
	if n := fetches.Load(); n != 1 {
		t.Errorf("keys fetched %d times, want 1", n)
	}

	// A changed reward no longer matches the signature.
	tampered := "ad_network=5450213213286189855&ad_unit=1234567890&custom_data=0a1b2c3d-0000-4000-8000-000000000001" +
		"&reward_amount=1&reward_item=Boost&timestamp=1700000000000&transaction_id=abc123&user_id=43"
	if _, err := v.Verify(ctx, tampered+"&signature="+sign(t, key, message)+"&key_id=1234"); !errors.Is(err, ErrInvalid) {
		t.Errorf("tampered callback: %v", err)
	}
	// Signed by someone else.
	other, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if _, err := v.Verify(ctx, message+"&signature="+sign(t, other, message)+"&key_id=1234"); !errors.Is(err, ErrInvalid) {
		t.Errorf("foreign signature: %v", err)
	}
	// Only what is signed is believed: a player appended after
	// the signature of a callback that names none is not read.
	bare := "ad_unit=1234567890&transaction_id=console"
	r, err = v.Verify(ctx, bare+"&signature="+sign(t, key, bare)+"&key_id=1234&user_id=42&custom_data=stolen-ticket")
	if err != nil {
		t.Fatal(err)
	}
	if r.UserID != "" {
		t.Errorf("unsigned parameters believed: %+v", r)
	}
	// A key not at hand, moments after a fetch, may have been rotated in:
	// Google is asked to send the callback again.
	if _, err := v.Verify(ctx, message+"&signature="+sign(t, key, message)+"&key_id=99"); !errors.Is(err, ErrKeysUnavailable) {
		t.Errorf("unknown key within the gap: %v", err)
	}
	// A key Google does not publish.
	now = now.Add(time.Minute)
	if _, err := v.Verify(ctx, message+"&signature="+sign(t, key, message)+"&key_id=99"); !errors.Is(err, ErrInvalid) {
		t.Errorf("unknown key: %v", err)
	}
	// No signature at all.
	if _, err := v.Verify(ctx, message); !errors.Is(err, ErrInvalid) {
		t.Errorf("unsigned callback: %v", err)
	}
}

func TestKeysAreFetchedSparinglyAndOutliveAnOutage(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	srv, fetches := googleKeys(t, 7, key)
	v := NewVerifier(srv.URL)
	now := time.Date(2026, 11, 9, 12, 0, 0, 0, time.UTC)
	v.now = func() time.Time { return now }
	ctx := context.Background()
	message := "ad_unit=1&custom_data=t&transaction_id=x&user_id=1"
	good := message + "&signature=" + sign(t, key, message) + "&key_id=7"
	if _, err := v.Verify(ctx, good); err != nil {
		t.Fatal(err)
	}
	// Forged callbacks naming unknown keys do not fetch again at once.
	for i := range 20 {
		if _, err := v.Verify(ctx, message+"&signature=AAAA&key_id="+fmt.Sprint(1000+i)); err == nil {
			t.Fatal("forged callback accepted")
		}
	}
	if n := fetches.Load(); n != 1 {
		t.Errorf("keys fetched %d times within the gap, want 1", n)
	}
	// A day on, with Google out of reach, the keys at hand still serve.
	srv.Close()
	now = now.Add(25 * time.Hour)
	if _, err := v.Verify(ctx, good); err != nil {
		t.Errorf("stale key during an outage: %v", err)
	}
}

func TestAnOutageAtStartIsNotAskedAboutForEveryCallback(t *testing.T) {
	var fetches atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		fetches.Add(1)
		http.Error(w, "down", http.StatusBadGateway)
	}))
	defer srv.Close()
	v := NewVerifier(srv.URL)
	now := time.Date(2026, 11, 9, 12, 0, 0, 0, time.UTC)
	v.now = func() time.Time { return now }
	for range 20 {
		_, err := v.Verify(context.Background(), "ad_unit=1&transaction_id=x&signature=AAAA&key_id=7")
		if err == nil || errors.Is(err, ErrInvalid) {
			t.Fatalf("callback during an outage: %v", err)
		}
	}
	if n := fetches.Load(); n != 1 {
		t.Errorf("keys fetched %d times within the gap, want 1", n)
	}
}
