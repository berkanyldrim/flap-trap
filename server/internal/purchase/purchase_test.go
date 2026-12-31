package purchase

import (
	"context"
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
	"fmt"
	"math/big"
	"net/http"
	"net/http/httptest"
	"regexp"
	"slices"
	"strings"
	"testing"
)

func TestAccount(t *testing.T) {
	if a := Account("ann"); a == Account("bob") || !regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-8[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`).MatchString(a) {
		t.Fatal(a)
	}
}

func keyPEM(t *testing.T, key any) []byte {
	t.Helper()
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	return pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der})
}

// check runs a purchase of the product "p" through a store.
func check(t *testing.T, s Store, proof string, want Purchase, wantErr bool, invalid bool) {
	t.Helper()
	got, err := s.Check(t.Context(), "p", proof)
	if got != want || (err != nil) != wantErr || errors.Is(err, ErrInvalid) != invalid {
		t.Errorf("%s: %+v, %v", proof, got, err)
	}
}

func TestGoogle(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/token" {
			w.Header().Set("Content-Type", "application/json")
			fmt.Fprint(w, `{"access_token":"secret","token_type":"Bearer","expires_in":3600}`)
			return
		}
		if r.Header.Get("Authorization") != "Bearer secret" {
			t.Errorf("no token: %v", r.Header)
		}
		answers := map[string]string{
			"/app/purchases/products/p/tokens/paid":      `{"orderId":"GPA.1","purchaseState":0,"obfuscatedExternalAccountId":"ann"}`,
			"/app/purchases/products/p/tokens/cancelled": `{"orderId":"GPA.2","purchaseState":1}`,
			"/app/purchases/products/p/tokens/pending":   `{"orderId":"GPA.3","purchaseState":2}`,
			"/app/purchases/products/p/tokens/odd":       `{}`,
			"/app/purchases/voidedpurchases":             `{"voidedPurchases":[{"orderId":"GPA.4"}],"tokenPagination":{"nextPageToken":"2"}}`,
		}
		if r.URL.Query().Get("token") == "2" {
			fmt.Fprint(w, `{"voidedPurchases":[{"orderId":"GPA.5"}]}`)
		} else if a, ok := answers[r.URL.Path]; ok {
			fmt.Fprint(w, a)
		} else if strings.HasSuffix(r.URL.Path, "/down") {
			w.WriteHeader(503)
		} else {
			w.WriteHeader(404)
		}
	}))
	defer srv.Close()
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	account, _ := json.Marshal(map[string]string{"type": "service_account", "client_email": "x@example.com",
		"private_key": string(keyPEM(t, key)), "token_uri": srv.URL + "/token"})
	s, err := NewGoogle("app", account)
	if err != nil {
		t.Fatal(err)
	}
	s.(*googlePlay).base = srv.URL + "/app"
	check(t, s, "paid", Purchase{"GPA.1", "ann"}, false, false)
	for _, bad := range []string{"cancelled", "pending", "odd", "unknown"} {
		check(t, s, bad, Purchase{}, true, true)
	}
	check(t, s, "down", Purchase{}, true, false) // to be asked again, not refused
	if ids, err := s.Refunded(t.Context(), nil); err != nil || !slices.Equal(ids, []string{"GPA.4", "GPA.5"}) {
		t.Error(ids, err)
	}
	if _, err := NewGoogle("app", []byte("{}")); err == nil {
		t.Error("took an empty key")
	}
}

func TestApple(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	host := func(unreleased bool, known map[string]transaction) string {
		srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			token := strings.Split(strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer "), ".")
			sum := sha256.Sum256([]byte(token[0] + "." + token[1]))
			sig, _ := base64.RawURLEncoding.DecodeString(token[2])
			if len(sig) != 64 || !ecdsa.Verify(&key.PublicKey, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:])) {
				t.Error("bad signature")
			}
			id := strings.TrimPrefix(r.URL.Path, "/inApps/v1/transactions/")
			tx, ok := known[id]
			switch {
			case unreleased:
				w.WriteHeader(401)
			case id == "down":
				w.WriteHeader(500)
			case !ok:
				w.WriteHeader(404)
			default:
				raw, _ := json.Marshal(tx)
				fmt.Fprintf(w, `{"signedTransactionInfo":"x.%s.y"}`, base64.RawURLEncoding.EncodeToString(raw))
			}
		}))
		t.Cleanup(srv.Close)
		return srv.URL
	}
	s, err := NewApple("app", "issuer", "KEY", keyPEM(t, key))
	if err != nil {
		t.Fatal(err)
	}
	a := s.(*appStore)
	real := host(false, map[string]transaction{"1": {"1", "app", "p", 0, "ANN"}, "2": {"2", "other", "p", 0, ""},
		"3": {"3", "app", "q", 0, ""}, "4": {"4", "app", "p", 99, ""}})
	sandbox := host(false, map[string]transaction{"5": {"5", "app", "p", 0, "bob"}})
	a.hosts = []string{real, sandbox}
	check(t, s, "1", Purchase{"1", "ann"}, false, false)
	check(t, s, "5", Purchase{"5", "bob"}, false, false)
	for _, bad := range []string{"2", "3", "4", "unknown"} {
		check(t, s, bad, Purchase{}, true, true)
	}
	check(t, s, "down", Purchase{}, true, false)
	// one that cannot be asked about does not hold up the others
	if ids, err := s.Refunded(t.Context(), []string{"down", "1", "4", "unknown"}); err == nil || !slices.Equal(ids, []string{"4"}) {
		t.Error(ids, err)
	}
	a.hosts = []string{host(true, nil), sandbox}
	check(t, s, "5", Purchase{"5", "bob"}, false, false)
	check(t, s, "1", Purchase{}, true, false) // the real store may know it
	if _, err := NewApple("app", "issuer", "KEY", []byte("nonsense")); err == nil {
		t.Error("took a broken key")
	}
}

type book struct{ back []string }

func (*book) Purchases(context.Context, string) ([]string, error) { return []string{"1", "2"}, nil }
func (b *book) Refund(_ context.Context, store, id string) error {
	b.back = append(b.back, store+":"+id)
	return nil
}

type halfDown struct{ Store }

func (halfDown) Refunded(context.Context, []string) ([]string, error) {
	return []string{"2"}, errors.New("down")
}

func TestTakeBack(t *testing.T) {
	var b book
	if err := takeBack(t.Context(), "apple", halfDown{}, &b); err == nil || !slices.Equal(b.back, []string{"apple:2"}) {
		t.Error(b.back, err)
	}
}
