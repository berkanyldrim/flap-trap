package admin

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha1"
	"crypto/subtle"
	"encoding/base32"
	"encoding/binary"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/berkanyldrim/noobducky/server/internal/ratelimit"
)

const (
	user     = "admin"
	cookie   = "flaptrap_admin"
	stay     = 12 * time.Hour
	codeStep = 30 // seconds an authenticator's code lasts
)

// door lets the operator in, with a name, a password and an authenticator app's code.
type door struct {
	password string
	key      []byte
	tries    *ratelimit.Limiter // by address

	mu   sync.Mutex
	used int64                // the step of the last code taken, so that none opens twice
	in   map[string]time.Time // open sessions and their ends; a restart closes them
}

func newDoor(password, key string) (*door, error) {
	if len(password) < 16 {
		return nil, errors.New("admin: the password needs 16 characters or more")
	}
	raw, err := base32.StdEncoding.DecodeString(strings.ToUpper(strings.TrimSpace(key)))
	if err != nil || len(raw) < 20 {
		return nil, errors.New("admin: the authenticator key must be 20 bytes or more in base32")
	}
	return &door{password: password, key: raw, tries: ratelimit.New(ratelimit.Rule{Every: time.Minute, Burst: 5}), in: map[string]time.Time{}}, nil
}

// code is the time-based one-time password of RFC 6238.
func code(key []byte, step int64) string {
	mac := hmac.New(sha1.New, key)
	binary.Write(mac, binary.BigEndian, step)
	sum := mac.Sum(nil)
	at := sum[len(sum)-1] & 15
	return fmt.Sprintf("%06d", binary.BigEndian.Uint32(sum[at:])&0x7fffffff%1_000_000)
}

// open starts a session, or returns "". A clock may be one step off.
func (d *door) open(name, password, digits string, now time.Time) string {
	right := name == user && subtle.ConstantTimeCompare([]byte(password), []byte(d.password)) == 1
	d.mu.Lock()
	defer d.mu.Unlock()
	step := now.Unix() / codeStep
	for s := step - 1; s <= step+1; s++ {
		if subtle.ConstantTimeCompare([]byte(digits), []byte(code(d.key, s))) == 1 && right && s > d.used {
			d.used = s
			token := rand.Text()
			d.in[token] = now.Add(stay)
			return token
		}
	}
	return ""
}

func (d *door) inside(r *http.Request) bool {
	c, err := r.Cookie(cookie)
	if err != nil {
		return false
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	if time.Now().After(d.in[c.Value]) {
		delete(d.in, c.Value)
		return false
	}
	return true
}

func setCookie(w http.ResponseWriter, token string, age int) {
	http.SetCookie(w, &http.Cookie{Name: cookie, Value: token, Path: "/admin/", MaxAge: age, HttpOnly: true, Secure: true, SameSite: http.SameSiteStrictMode})
}

func (p *panel) loginPage(w http.ResponseWriter, r *http.Request) { p.show(w, r, 200, "login", nil) }

func (p *panel) login(w http.ResponseWriter, r *http.Request) {
	ip := ratelimit.ClientIP(r)
	if ok, _ := p.door.tries.Allow(ratelimit.Key(ip)); !ok {
		p.show(w, r, 429, "login", "Çok fazla deneme oldu. Birkaç dakika sonra tekrar dene.")
		return
	}
	token := p.door.open(r.PostFormValue("user"), r.PostFormValue("password"), strings.ReplaceAll(r.PostFormValue("code"), " ", ""), time.Now())
	if token == "" {
		slog.Warn("admin: sign-in refused", "ip", ip)
		p.show(w, r, 401, "login", "Kullanıcı adı, şifre ya da kod yanlış. Her kod bir kez kullanılır; yenisini bekleyip tekrar dene.")
		return
	}
	slog.Info("admin: signed in", "ip", ip)
	setCookie(w, token, int(stay.Seconds()))
	http.Redirect(w, r, "/admin/", http.StatusSeeOther)
}

func (p *panel) logout(w http.ResponseWriter, r *http.Request) {
	if c, err := r.Cookie(cookie); err == nil {
		p.door.mu.Lock()
		delete(p.door.in, c.Value)
		p.door.mu.Unlock()
	}
	setCookie(w, "", -1)
	http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
}
