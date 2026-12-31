package purchase

import (
	"context"
	"crypto/ecdsa"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"
)

type appStore struct {
	bundle, issuer, keyID string
	key                   *ecdsa.PrivateKey
	client                *http.Client
	hosts                 []string
}

// NewApple asks the App Store Server API about the app bundle. key is the .p8
// file of an "In-App Purchase" key, keyID its name and issuer the account's.
func NewApple(bundle, issuer, keyID string, key []byte) (Store, error) {
	block, _ := pem.Decode(key)
	if block == nil {
		return nil, errors.New("purchase: apple key: not a .p8 file")
	}
	k, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return nil, fmt.Errorf("purchase: apple key: %w", err)
	}
	ec, ok := k.(*ecdsa.PrivateKey)
	if !ok || issuer == "" || keyID == "" {
		return nil, errors.New("purchase: apple key: wrong kind of key, or no issuer or key ID")
	}
	// Purchases on TestFlight and by Apple's reviewers are free and known only
	// to the sandbox. Reviewers use this same server, so it takes them.
	return &appStore{bundle, issuer, keyID, ec, &http.Client{Timeout: 4 * time.Second},
		[]string{"https://api.storekit.itunes.apple.com", "https://api.storekit-sandbox.itunes.apple.com"}}, nil
}

type transaction struct {
	ID      string `json:"transactionId"`
	Bundle  string `json:"bundleId"`
	Product string `json:"productId"`
	Revoked int64  `json:"revocationDate"`
	Account string `json:"appAccountToken"`
}

func (a *appStore) Check(ctx context.Context, product, id string) (Purchase, error) {
	t, err := a.find(ctx, id)
	if err != nil {
		return Purchase{}, err
	}
	if t.ID == "" || t.Bundle != a.bundle || t.Product != product || t.Revoked != 0 {
		return Purchase{}, ErrInvalid
	}
	return Purchase{t.ID, strings.ToLower(t.Account)}, nil
}

// shortcut: one call for each purchase of the last 95 days, fine for hundreds;
// take Apple's server notifications when there are thousands.
func (a *appStore) Refunded(ctx context.Context, ids []string) (back []string, err error) {
	for _, id := range ids {
		t, wrong := a.find(ctx, id)
		if wrong != nil && !errors.Is(wrong, ErrInvalid) {
			err = wrong
		} else if t.Revoked != 0 {
			back = append(back, id)
		}
	}
	return back, err
}

// find looks in the real store, then in the sandbox. Until the app is first
// released the real one answers 401 even to a good key.
func (a *appStore) find(ctx context.Context, id string) (t transaction, err error) {
	bearer, err := a.token()
	if err != nil {
		return t, err
	}
	var refused error
	for _, host := range a.hosts {
		var body struct {
			Signed string `json:"signedTransactionInfo"`
		}
		status, err := getJSON(ctx, a.client, host+"/inApps/v1/transactions/"+url.PathEscape(id), bearer, &body)
		switch {
		case status == 404 || status == 400:
			continue
		case status == 401:
			refused = err
			continue
		case err != nil:
			return t, err
		}
		// It comes from Apple over TLS, so its signature is not checked again.
		parts := strings.Split(body.Signed, ".")
		if len(parts) != 3 {
			return t, errors.New("purchase: apple: not a signed transaction")
		}
		raw, err := base64.RawURLEncoding.DecodeString(parts[1])
		if err == nil {
			err = json.Unmarshal(raw, &t)
		}
		return t, err
	}
	if refused != nil { // it may be there all the same
		return t, refused
	}
	return t, ErrInvalid
}

// token is the JWT that Apple wants with every call.
func (a *appStore) token() (string, error) {
	now := time.Now()
	header, _ := json.Marshal(map[string]string{"alg": "ES256", "kid": a.keyID, "typ": "JWT"})
	claims, _ := json.Marshal(map[string]any{"iss": a.issuer, "iat": now.Unix(), "exp": now.Add(5 * time.Minute).Unix(),
		"aud": "appstoreconnect-v1", "bid": a.bundle})
	enc := base64.RawURLEncoding
	text := enc.EncodeToString(header) + "." + enc.EncodeToString(claims)
	sum := sha256.Sum256([]byte(text))
	r, s, err := ecdsa.Sign(rand.Reader, a.key, sum[:])
	if err != nil {
		return "", err
	}
	sig := make([]byte, 64)
	r.FillBytes(sig[:32])
	s.FillBytes(sig[32:])
	return text + "." + enc.EncodeToString(sig), nil
}
