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
	"html/template"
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
	tooMany  = "Çok fazla deneme oldu. Birkaç dakika sonra tekrar dene."
)

// door lets the operator in, with a name, a password and an authenticator app's
// code. The first sign-in has no code yet: it leads to setting the app up.
type door struct {
	password string
	tries    *ratelimit.Limiter // by address

	mu   sync.Mutex
	used int64              // the step of the last code taken, so that none opens twice
	in   map[string]session // by token; a restart closes them
}

type session struct {
	until time.Time
	key   []byte // of the app that is being set up; until then nothing else opens
}

func newDoor(password string) (*door, error) {
	if len(password) < 16 {
		return nil, errors.New("admin: the password needs 16 characters or more")
	}
	return &door{password: password, tries: ratelimit.New(ratelimit.Rule{Every: time.Minute, Burst: 10}), in: map[string]session{}}, nil
}

// code is the time-based one-time password of RFC 6238.
func code(key []byte, step int64) string {
	mac := hmac.New(sha1.New, key)
	binary.Write(mac, binary.BigEndian, step)
	sum := mac.Sum(nil)
	at := sum[len(sum)-1] & 15
	return fmt.Sprintf("%06d", binary.BigEndian.Uint32(sum[at:])&0x7fffffff%1_000_000)
}

func (d *door) knows(name, password string) bool {
	return name == user && subtle.ConstantTimeCompare([]byte(password), []byte(d.password)) == 1
}

// spend takes a code, once. A clock may be one step off.
func (d *door) spend(key []byte, digits string, now time.Time) bool {
	digits = strings.ReplaceAll(digits, " ", "")
	d.mu.Lock()
	defer d.mu.Unlock()
	step := now.Unix() / codeStep
	for s := step - 1; s <= step+1; s++ {
		if subtle.ConstantTimeCompare([]byte(digits), []byte(code(key, s))) == 1 && s > d.used {
			d.used = s
			return true
		}
	}
	return false
}

func (d *door) open(s session) (token string) {
	d.mu.Lock()
	defer d.mu.Unlock()
	token = rand.Text()
	d.in[token] = s
	return token
}

func (d *door) close(r *http.Request) {
	if c, err := r.Cookie(cookie); err == nil {
		d.mu.Lock()
		defer d.mu.Unlock()
		delete(d.in, c.Value)
	}
}

func (d *door) session(r *http.Request) (session, bool) {
	c, err := r.Cookie(cookie)
	if err != nil {
		return session{}, false
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	s := d.in[c.Value]
	if time.Now().After(s.until) {
		delete(d.in, c.Value)
		return session{}, false
	}
	return s, true
}

func (d *door) inside(r *http.Request) bool {
	s, ok := d.session(r)
	return ok && s.key == nil
}

func setCookie(w http.ResponseWriter, token string, age int) {
	http.SetCookie(w, &http.Cookie{Name: cookie, Value: token, Path: "/admin/", MaxAge: age, HttpOnly: true, Secure: true, SameSite: http.SameSiteStrictMode})
}

func (p *panel) loginPage(w http.ResponseWriter, r *http.Request) { p.show(w, r, 200, "login", nil) }

// enter opens a session. One that sets up the app is short.
func (p *panel) enter(w http.ResponseWriter, r *http.Request, key []byte, life time.Duration, page string) {
	p.door.close(r)
	setCookie(w, p.door.open(session{time.Now().Add(life), key}), int(life.Seconds()))
	http.Redirect(w, r, page, http.StatusSeeOther)
}

func (p *panel) login(w http.ResponseWriter, r *http.Request) {
	ip := ratelimit.ClientIP(r)
	if ok, _ := p.door.tries.Allow(ratelimit.Key(ip)); !ok {
		p.show(w, r, 429, "login", tooMany)
		return
	}
	key, err := p.db.AdminKey(r.Context())
	if err != nil {
		fail(w, err)
		return
	}
	right := p.door.knows(r.PostFormValue("user"), r.PostFormValue("password"))
	if right && key == nil {
		fresh := make([]byte, 20)
		rand.Read(fresh)
		slog.Info("admin: setting up the authenticator app", "ip", ip)
		p.enter(w, r, fresh, 15*time.Minute, "/admin/setup")
		return
	}
	if !right || !p.door.spend(key, r.PostFormValue("code"), time.Now()) {
		slog.Warn("admin: sign-in refused", "ip", ip)
		p.show(w, r, 401, "login", "Kullanıcı adı, şifre ya da kod yanlış. Her kod bir kez kullanılır; yenisini bekleyip tekrar dene.")
		return
	}
	slog.Info("admin: signed in", "ip", ip)
	p.enter(w, r, nil, stay, "/admin/")
}

// setup shows the new app's key, and keeps it once the app's code proves that
// it was typed in right.
func (p *panel) setup(w http.ResponseWriter, r *http.Request) {
	s, ok := p.door.session(r)
	if !ok || s.key == nil {
		http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
		return
	}
	text := base32.StdEncoding.EncodeToString(s.key)
	data := map[string]any{"Key": text, "Error": "",
		"Link": template.URL("otpauth://totp/Flap%20Trap:admin?issuer=Flap%20Trap&secret=" + text)}
	if r.Method != http.MethodPost {
		p.show(w, r, 200, "setup", data)
		return
	}
	ip := ratelimit.ClientIP(r)
	if ok, _ := p.door.tries.Allow(ratelimit.Key(ip)); !ok {
		data["Error"] = tooMany
		p.show(w, r, 429, "setup", data)
		return
	}
	if !p.door.spend(s.key, r.PostFormValue("code"), time.Now()) {
		data["Error"] = "Kod tutmadı. Anahtarı doğru yazdığına ve telefonunun saatinin doğru olduğuna bak."
		p.show(w, r, 401, "setup", data)
		return
	}
	first, err := p.db.SetAdminKey(r.Context(), s.key)
	if err != nil {
		fail(w, err)
		return
	}
	if !first { // another sign-in was quicker: its app counts
		p.door.close(r)
		p.show(w, r, 409, "login", "2FA bu arada başka bir girişten kuruldu. O uygulamanın koduyla gir.")
		return
	}
	slog.Info("admin: authenticator app set up", "ip", ip)
	p.enter(w, r, nil, stay, "/admin/")
}

func (p *panel) logout(w http.ResponseWriter, r *http.Request) {
	p.door.close(r)
	setCookie(w, "", -1)
	http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
}
