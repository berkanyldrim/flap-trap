// Package push sends notices to phones: through Firebase Cloud Messaging to
// Android, and straight through Apple's service to the iPhone.
package push

import (
	"bytes"
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/rand"
	"crypto/rsa"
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

// ErrGone is a phone that no longer has the game, or never had it.
var ErrGone = errors.New("push: no such phone")

const channel = "match" // the same as in app/addons/push/Push.java

type Message struct {
	Title, Body string
	Room        string        // opened by a tap on the notice
	Life        time.Duration // after that it is no use to anybody
}

// Sender reaches the phones of one platform.
type Sender interface {
	Send(ctx context.Context, phone string, m Message) error
}

var client = &http.Client{Timeout: 10 * time.Second}

// pass is a credential that is used again until it gets old.
type pass struct {
	mu    sync.Mutex
	value string
	until time.Time
}

func (p *pass) get(fresh func() (string, time.Duration, error)) (string, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if time.Now().Before(p.until) {
		return p.value, nil
	}
	v, life, err := fresh()
	if err == nil {
		p.value, p.until = v, time.Now().Add(life)
	}
	return v, err
}

/* ---- Android ---- */

// FCM is Firebase Cloud Messaging, signed in to with a service account.
type FCM struct {
	account struct {
		Project string `json:"project_id"`
		Email   string `json:"client_email"`
		Key     string `json:"private_key"`
		Tokens  string `json:"token_uri"`
	}
	key  *rsa.PrivateKey
	pass pass
	base string
}

// NewFCM takes the service account's key file, as Firebase gives it.
func NewFCM(file []byte) (*FCM, error) {
	f := &FCM{base: "https://fcm.googleapis.com"}
	if err := json.Unmarshal(file, &f.account); err != nil {
		return nil, fmt.Errorf("push: service account: %w", err)
	}
	key, err := parseKey[*rsa.PrivateKey]([]byte(f.account.Key))
	if err != nil {
		return nil, fmt.Errorf("push: service account: %w", err)
	}
	f.key = key
	return f, nil
}

func (f *FCM) signIn(ctx context.Context) (string, time.Duration, error) {
	now := time.Now()
	jwt, err := sign(f.key, obj{"alg": "RS256", "typ": "JWT"}, obj{"iss": f.account.Email, "aud": f.account.Tokens,
		"scope": "https://www.googleapis.com/auth/firebase.messaging", "iat": now.Unix(), "exp": now.Add(time.Hour).Unix()})
	if err != nil {
		return "", 0, err
	}
	form := url.Values{"grant_type": {"urn:ietf:params:oauth:grant-type:jwt-bearer"}, "assertion": {jwt}}
	status, body, err := post(ctx, f.account.Tokens, http.Header{"Content-Type": {"application/x-www-form-urlencoded"}}, []byte(form.Encode()))
	if err != nil {
		return "", 0, err
	}
	var got struct {
		Token string `json:"access_token"`
		Life  int    `json:"expires_in"`
	}
	if status != 200 || json.Unmarshal(body, &got) != nil || got.Token == "" {
		return "", 0, fmt.Errorf("push: Google sign-in answered %d: %s", status, body)
	}
	return got.Token, time.Duration(got.Life)*time.Second - time.Minute, nil
}

func (f *FCM) Send(ctx context.Context, phone string, m Message) error {
	token, err := f.pass.get(func() (string, time.Duration, error) { return f.signIn(ctx) })
	if err != nil {
		return err
	}
	b, err := json.Marshal(obj{"message": obj{
		"token":        phone,
		"notification": obj{"title": m.Title, "body": m.Body},
		"data":         obj{"room": m.Room},
		"android": obj{"priority": "high", "ttl": fmt.Sprintf("%ds", int(m.Life.Seconds())), "collapse_key": channel,
			"notification": obj{"channel_id": channel, "tag": channel}},
	}})
	if err != nil {
		return err
	}
	status, body, err := post(ctx, f.base+"/v1/projects/"+f.account.Project+"/messages:send",
		http.Header{"Authorization": {"Bearer " + token}, "Content-Type": {"application/json"}}, b)
	switch {
	case err != nil:
		return err
	case status == 200:
		return nil
	case bytes.Contains(body, []byte(`"UNREGISTERED"`)), bytes.Contains(body, []byte(`"SENDER_ID_MISMATCH"`)):
		return ErrGone
	}
	return fmt.Errorf("push: Firebase answered %d: %s", status, body)
}

/* ---- iPhone ---- */

// APNs is Apple's push service, signed in to with a key of the team.
type APNs struct {
	key                *ecdsa.PrivateKey
	keyID, team, topic string
	pass               pass
	base               string
}

// NewAPNs takes the .p8 file, its ID and the app as TEAMID.bundle.id.
func NewAPNs(file []byte, keyID, app string) (*APNs, error) {
	key, err := parseKey[*ecdsa.PrivateKey](file)
	if err != nil {
		return nil, fmt.Errorf("push: Apple key: %w", err)
	}
	team, topic, _ := strings.Cut(app, ".")
	if keyID == "" || topic == "" {
		return nil, errors.New("push: Apple needs the key's ID and the app's")
	}
	// Builds from TestFlight and the App Store; those that Xcode installs use another address.
	return &APNs{key: key, keyID: keyID, team: team, topic: topic, base: "https://api.push.apple.com"}, nil
}

func (a *APNs) Send(ctx context.Context, phone string, m Message) error {
	token, err := a.pass.get(func() (string, time.Duration, error) {
		jwt, err := sign(a.key, obj{"alg": "ES256", "kid": a.keyID}, obj{"iss": a.team, "iat": time.Now().Unix()})
		return jwt, 40 * time.Minute, err // Apple takes one for an hour, and not a new one within 20 minutes
	})
	if err != nil {
		return err
	}
	b, err := json.Marshal(obj{"aps": obj{"alert": obj{"title": m.Title, "body": m.Body}, "sound": "default"}, "room": m.Room})
	if err != nil {
		return err
	}
	status, body, err := post(ctx, a.base+"/3/device/"+phone, http.Header{"Authorization": {"bearer " + token}, "Apns-Topic": {a.topic},
		"Apns-Push-Type": {"alert"}, "Apns-Priority": {"10"}, "Apns-Collapse-Id": {channel},
		"Apns-Expiration": {strconv.FormatInt(time.Now().Add(m.Life).Unix(), 10)}}, b)
	switch {
	case err != nil:
		return err
	case status == 200:
		return nil
	case status == 410, bytes.Contains(body, []byte(`"BadDeviceToken"`)), bytes.Contains(body, []byte(`"DeviceTokenNotForTopic"`)):
		return ErrGone
	}
	return fmt.Errorf("push: Apple answered %d: %s", status, body)
}

/* ---- both ---- */

type obj = map[string]any

func post(ctx context.Context, to string, h http.Header, body []byte) (int, []byte, error) {
	q, err := http.NewRequestWithContext(ctx, "POST", to, bytes.NewReader(body))
	if err != nil {
		return 0, nil, err
	}
	q.Header = h
	res, err := client.Do(q)
	if err != nil {
		return 0, nil, err
	}
	defer res.Body.Close()
	b, err := io.ReadAll(io.LimitReader(res.Body, 64<<10))
	return res.StatusCode, b, err
}

func parseKey[K any](file []byte) (key K, err error) {
	block, _ := pem.Decode(file)
	if block == nil {
		return key, errors.New("not a PEM key")
	}
	any, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return key, err
	}
	key, ok := any.(K)
	if !ok {
		return key, fmt.Errorf("a key of the wrong kind: %T", any)
	}
	return key, nil
}

// sign makes a JSON Web Token.
func sign(key crypto.Signer, head, claims obj) (string, error) {
	h, err := json.Marshal(head)
	if err != nil {
		return "", err
	}
	c, err := json.Marshal(claims)
	if err != nil {
		return "", err
	}
	b64 := base64.RawURLEncoding.EncodeToString
	text := b64(h) + "." + b64(c)
	sum := sha256.Sum256([]byte(text))
	var sig []byte
	if ec, ok := key.(*ecdsa.PrivateKey); ok { // a token has the two numbers side by side, not in ASN.1
		r, s, err := ecdsa.Sign(rand.Reader, ec, sum[:])
		if err != nil {
			return "", err
		}
		sig = append(r.FillBytes(make([]byte, 32)), s.FillBytes(make([]byte, 32))...)
	} else if sig, err = key.Sign(rand.Reader, sum[:], crypto.SHA256); err != nil {
		return "", err
	}
	return text + "." + b64(sig), nil
}
