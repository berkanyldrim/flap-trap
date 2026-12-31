package admin

import (
	"bytes"
	"context"
	"encoding/base32"
	"io"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"net/url"
	"regexp"
	"strings"
	"testing"
	"time"

	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
	"github.com/berkanyldrim/noobducky/server/internal/match"
	"github.com/berkanyldrim/noobducky/server/internal/oidc"
	"github.com/berkanyldrim/noobducky/server/internal/store"
	"github.com/berkanyldrim/noobducky/server/internal/store/storetest"
)

const password = "correct horse battery"

func TestCode(t *testing.T) {
	for at, want := range map[int64]string{59: "287082", 1111111109: "081804", 2000000000: "279037"} { // RFC 6238, appendix B
		if got := code([]byte("12345678901234567890"), at/codeStep); got != want {
			t.Errorf("code at %d = %s, want %s", at, got, want)
		}
	}
}

func TestDoor(t *testing.T) {
	if _, err := newDoor("short"); err == nil {
		t.Error("a short password is taken")
	}
	d, err := newDoor(password)
	if err != nil {
		t.Fatal(err)
	}
	if !d.knows(user, password) || d.knows("root", password) || d.knows("", password) || d.knows(user, "wrong") {
		t.Error("the door takes the wrong name or password")
	}
	key, now := []byte("12345678901234567890"), time.Unix(2000000000, 0)
	if d.spend(key, "000000", now) || d.spend(key, "", now) {
		t.Error("a wrong code is taken")
	}
	if !d.spend(key, "279 037", now) || d.spend(key, "279037", now) {
		t.Error("the right code is not taken exactly once")
	}
}

type browser struct {
	t    *testing.T
	base string
	http *http.Client
}

func (b browser) get(want int, path string) string {
	b.t.Helper()
	res, err := b.http.Get(b.base + path)
	return b.read(want, path, res, err)
}

func (b browser) post(want int, path string, form url.Values) string {
	b.t.Helper()
	res, err := b.http.PostForm(b.base+path, form)
	return b.read(want, path, res, err)
}

func (b browser) read(want int, path string, res *http.Response, err error) string {
	b.t.Helper()
	if err != nil {
		b.t.Fatal(err)
	}
	defer res.Body.Close()
	body, _ := io.ReadAll(res.Body)
	if res.StatusCode != want {
		b.t.Fatalf("%s = %d, want %d: %s", path, res.StatusCode, want, body)
	}
	return string(body)
}

func TestPanel(t *testing.T) {
	ctx := context.Background()
	db := storetest.New(t)
	join := func(name string) (id, token string) {
		token, err := db.SignIn(ctx, "google", oidc.Identity{Subject: name, Email: strings.ToLower(name) + "@example.com", EmailVerified: true}, store.NewPlayer{Username: name, Name: name})
		if err != nil {
			t.Fatal(err)
		}
		id, err = db.Session(ctx, token)
		if err != nil {
			t.Fatal(err)
		}
		return id, token
	}
	good, _ := join("Pamuk")
	bad, badToken := join("Çakal")
	if _, err := db.Report(ctx, good, bad, []store.Said{{By: "Çakal", Text: "<script>kötü söz</script>"}}); err != nil {
		t.Fatal(err)
	}
	h, err := New(match.NewHub(db.Record, nil), db, &cosmetics.Catalog{Packs: []cosmetics.Pack{{ID: "pearls_100", Pearls: 100}}}, password)
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewTLSServer(h) // the cookie needs HTTPS
	t.Cleanup(srv.Close)
	b := browser{t, srv.URL, srv.Client()}
	b.http.Jar, _ = cookiejar.New(nil)

	// Outside, nothing is seen or done.
	for _, path := range []string{"/admin/", "/admin/players", "/admin/players/" + bad, "/admin/till"} {
		if page := b.get(200, path); !strings.Contains(page, `name="password"`) || strings.Contains(page, "akal") {
			t.Errorf("%s is open to strangers", path)
		}
	}
	b.post(200, "/admin/players/"+bad+"/ban", url.Values{"on": {"1"}})
	if who, _ := db.Found(ctx, bad); who.Banned {
		t.Fatal("a stranger banned a player")
	}
	b.post(401, "/admin/login", url.Values{"user": {user}, "password": {"wrong"}})

	// The first sign-in sets up the app, and opens nothing before that.
	page := b.post(200, "/admin/login", url.Values{"user": {user}, "password": {password}})
	secret, err := base32.StdEncoding.DecodeString(regexp.MustCompile(`secret=([A-Z2-7]{32})`).FindStringSubmatch(page)[1])
	if err != nil {
		t.Fatal(err)
	}
	if page = b.get(200, "/admin/players"); strings.Contains(page, "akal") {
		t.Error("the panel is open before the app is set up")
	}
	b.post(401, "/admin/setup", url.Values{"code": {"1"}})
	if kept, _ := db.AdminKey(ctx); kept != nil {
		t.Error("a wrong code set up the app")
	}
	now := time.Now().Unix() / codeStep
	b.post(200, "/admin/setup", url.Values{"code": {code(secret, now)}})
	if kept, _ := db.AdminKey(ctx); !bytes.Equal(kept, secret) {
		t.Error("the app's key is not kept")
	}
	if first, _ := db.SetAdminKey(ctx, []byte("another")); first {
		t.Error("a second app took the first one's place")
	}

	// From then on the password alone does not do.
	b.post(200, "/admin/logout", nil)
	b.post(401, "/admin/login", url.Values{"user": {user}, "password": {password}})
	b.post(200, "/admin/login", url.Values{"user": {user}, "password": {password}, "code": {code(secret, now+1)}})

	// A form from another site does nothing.
	q, _ := http.NewRequest("POST", srv.URL+"/admin/players/"+bad+"/ban", strings.NewReader("on=1"))
	q.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	q.Header.Set("Sec-Fetch-Site", "cross-site")
	res, err := b.http.Do(q)
	b.read(403, "a foreign form", res, err)

	page = b.get(200, "/admin/")
	if !strings.Contains(page, "&lt;script&gt;kötü söz") || strings.Contains(page, "<script>") {
		t.Error("the reported chat is missing or not escaped")
	}
	form := regexp.MustCompile(`/admin/reports/\d+`).FindString(page)
	if page = b.post(200, form, url.Values{"mute": {"1"}}); !strings.Contains(page, "Bekleyen şikâyet yok") {
		t.Error("the judged report still waits")
	}
	if p, _ := db.Player(ctx, bad); !p.Muted {
		t.Error("the reported player may still chat")
	}
	b.post(200, "/admin/players/"+bad+"/mute", url.Values{"on": {"0"}})
	if p, _ := db.Player(ctx, bad); p.Muted {
		t.Error("the chat did not come back")
	}

	if page = b.get(200, "/admin/players?q=cakal"); !strings.Contains(page, "Çakal") || strings.Contains(page, "Pamuk") {
		t.Error("the search does not find by name alone")
	}
	if page = b.get(200, "/admin/players?q=PAMUK@"); !strings.Contains(page, "Pamuk") {
		t.Error("the search does not find by address")
	}
	b.get(404, "/admin/players/nobody")

	gift := func(amount, currency, form string) {
		b.post(200, "/admin/players/"+good+"/gift", url.Values{"amount": {amount}, "currency": {currency}, "form": {form}})
	}
	gift("50", "pearls", "a")
	gift("50", "pearls", "a") // the button pressed twice
	gift("-20", "pearls", "b")
	gift("-500", "pearls", "c") // more than there is
	gift("10001", "pearls", "d")
	gift("7", "crumbs", "e")
	if p, _ := db.Player(ctx, good); p.Pearls != 30 || p.Crumbs != 7 {
		t.Errorf("%d pearls and %d crumbs, want 30 and 7", p.Pearls, p.Crumbs)
	}
	if err := db.Credit(ctx, good, "google", "GPA.1", 100); err != nil {
		t.Fatal(err)
	}
	if page = b.get(200, "/admin/till"); !strings.Contains(page, "1 adet") || !strings.Contains(page, "Satın alma, Google Play") || !strings.Contains(page, "Panelden") {
		t.Error("the till misses a purchase or a gift")
	}
	b.get(200, "/admin/players/"+good)

	// A banned player is out at once and cannot come back until let in.
	back := func() error {
		_, err := db.SignIn(ctx, "google", oidc.Identity{Subject: "Çakal"}, store.NewPlayer{})
		return err
	}
	b.post(200, "/admin/players/"+bad+"/ban", url.Values{"on": {"1"}})
	if _, err := db.Session(ctx, badToken); err != store.ErrNoPlayer {
		t.Errorf("the banned player's session: %v", err)
	}
	if err := back(); err != store.ErrBanned {
		t.Errorf("the banned player signs in: %v", err)
	}
	b.post(200, "/admin/players/"+bad+"/ban", url.Values{"on": {"0"}})
	if err := back(); err != nil {
		t.Errorf("the player let in again: %v", err)
	}

	b.post(200, "/admin/logout", nil)
	if page = b.get(200, "/admin/"); !strings.Contains(page, `name="password"`) {
		t.Error("still inside after signing out")
	}
	for range 4 {
		b.post(401, "/admin/login", url.Values{"user": {user}, "password": {"wrong"}})
	}
	b.post(429, "/admin/login", url.Values{"user": {user}, "password": {password}, "code": {"1"}})
}
