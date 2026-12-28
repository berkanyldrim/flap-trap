// Package admob checks AdMob's server-side verification (SSV) callbacks
// for rewarded videos (docs/ADS.md).
//
// When a player has watched a rewarded video, Google calls the URL set on
// the ad unit with the reward's details and an ECDSA signature over them.
// The keys that sign are published by Google and rotate; the verifier
// fetches them, keeps them a day and fetches them again when a callback
// names a key it does not know.
package admob

import (
	"context"
	"crypto/ecdsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"sync"
	"time"
)

// KeysURL is where Google publishes the keys that sign the callbacks.
const KeysURL = "https://www.gstatic.com/admob/reward/verifier-keys.json"

// keysLifetime is how long fetched keys are trusted before they are
// fetched again; refetchGap is the least time between two fetches, so
// that forged callbacks, or an outage at Google, cannot make the verifier
// hammer it. It is shorter than the seconds over which Google repeats a
// callback that was answered "try again", so that a callback signed with
// a key rotated in just now is still honoured.
const (
	keysLifetime = 24 * time.Hour
	refetchGap   = 3 * time.Second
)

// ErrInvalid is a callback that is not signed by Google or is malformed.
var ErrInvalid = errors.New("admob: invalid callback")

// ErrKeysUnavailable is a callback that cannot be checked right now: its
// key is not at hand and Google's keys were asked for a moment ago. The
// callback may be good; Google should send it again.
var ErrKeysUnavailable = errors.New("admob: signing keys unavailable")

// Reward is a verified callback: a video watched to its end.
type Reward struct {
	AdUnit string
	// UserID is what the app set on the video: the player's id.
	UserID        string
	TransactionID string
}

// Verifier checks callbacks. It is safe for concurrent use.
type Verifier struct {
	url    string
	client *http.Client

	mu      sync.Mutex
	keys    map[int64]*ecdsa.PublicKey
	fetched time.Time // the last fetch that succeeded
	tried   time.Time // the last fetch, whatever came of it
	now     func() time.Time
}

// NewVerifier returns a verifier that fetches Google's keys from keysURL
// (KeysURL in production).
func NewVerifier(keysURL string) *Verifier {
	return &Verifier{url: keysURL, client: &http.Client{Timeout: 10 * time.Second}, now: time.Now}
}

// Verify checks the raw query string of a callback and returns its reward.
func (v *Verifier) Verify(ctx context.Context, rawQuery string) (Reward, error) {
	// The signature covers everything before it; signature and key_id are
	// always the last two parameters. Only what is signed is believed:
	// anything appended after the signature is read for the signature and
	// its key alone.
	message, tail, ok := strings.Cut(rawQuery, "&signature=")
	if !ok {
		return Reward{}, fmt.Errorf("%w: no signature", ErrInvalid)
	}
	signed, err := url.ParseQuery(message)
	if err != nil {
		return Reward{}, fmt.Errorf("%w: %v", ErrInvalid, err)
	}
	unsigned, err := url.ParseQuery("signature=" + tail)
	if err != nil {
		return Reward{}, fmt.Errorf("%w: %v", ErrInvalid, err)
	}
	keyID, err := strconv.ParseInt(unsigned.Get("key_id"), 10, 64)
	if err != nil {
		return Reward{}, fmt.Errorf("%w: key_id", ErrInvalid)
	}
	sig, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(unsigned.Get("signature"), "="))
	if err != nil {
		return Reward{}, fmt.Errorf("%w: signature encoding", ErrInvalid)
	}
	key, err := v.key(ctx, keyID)
	if err != nil {
		return Reward{}, err
	}
	digest := sha256.Sum256([]byte(message))
	if !ecdsa.VerifyASN1(key, digest[:], sig) {
		return Reward{}, fmt.Errorf("%w: bad signature", ErrInvalid)
	}
	r := Reward{
		AdUnit:        signed.Get("ad_unit"),
		UserID:        signed.Get("user_id"),
		TransactionID: signed.Get("transaction_id"),
	}
	if r.TransactionID == "" {
		return Reward{}, fmt.Errorf("%w: no transaction_id", ErrInvalid)
	}
	return r, nil
}

// key returns the public key with id. Keys at hand and still fresh answer
// at once. Otherwise Google's keys are fetched, at most once a refetchGap
// and outside the lock, so that callbacks never queue behind a fetch:
// while one was made a moment ago, a key at hand (even stale) still
// serves, and a key not at hand is ErrKeysUnavailable. A key that a fetch
// just made does not hold is ErrInvalid.
func (v *Verifier) key(ctx context.Context, id int64) (*ecdsa.PublicKey, error) {
	v.mu.Lock()
	k, known := v.keys[id]
	now := v.now()
	if known && now.Sub(v.fetched) < keysLifetime {
		v.mu.Unlock()
		return k, nil
	}
	if !v.tried.IsZero() && now.Sub(v.tried) < refetchGap {
		v.mu.Unlock()
		if known {
			return k, nil
		}
		return nil, fmt.Errorf("%w: key %d", ErrKeysUnavailable, id)
	}
	v.tried = now
	v.mu.Unlock()

	keys, err := v.fetch(context.WithoutCancel(ctx)) // it is for everybody: one caller hanging up must not fail it
	if err != nil {
		if known {
			return k, nil
		}
		return nil, err
	}
	v.mu.Lock()
	v.keys, v.fetched = keys, now
	v.mu.Unlock()
	if k, ok := keys[id]; ok {
		return k, nil
	}
	return nil, fmt.Errorf("%w: unknown key %d", ErrInvalid, id)
}

func (v *Verifier) fetch(ctx context.Context) (map[int64]*ecdsa.PublicKey, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, v.url, nil)
	if err != nil {
		return nil, err
	}
	res, err := v.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("admob: fetch keys: %w", err)
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("admob: fetch keys: %s", res.Status)
	}
	var body struct {
		Keys []struct {
			KeyID int64  `json:"keyId"`
			PEM   string `json:"pem"`
		} `json:"keys"`
	}
	if err := json.NewDecoder(io.LimitReader(res.Body, 1<<20)).Decode(&body); err != nil {
		return nil, fmt.Errorf("admob: decode keys: %w", err)
	}
	keys := make(map[int64]*ecdsa.PublicKey, len(body.Keys))
	for _, k := range body.Keys {
		block, _ := pem.Decode([]byte(k.PEM))
		if block == nil {
			continue
		}
		pub, err := x509.ParsePKIXPublicKey(block.Bytes)
		if err != nil {
			continue
		}
		if ec, ok := pub.(*ecdsa.PublicKey); ok {
			keys[k.KeyID] = ec
		}
	}
	if len(keys) == 0 {
		return nil, errors.New("admob: no usable keys")
	}
	return keys, nil
}
