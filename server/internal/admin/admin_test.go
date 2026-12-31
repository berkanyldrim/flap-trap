package admin

import (
	"context"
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

const (
	password = "correct horse battery"
	key      = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" // "12345678901234567890", from RFC 6238
)

func TestCode(t *testing.T) {
	for at, want := range map[int64]string{59: "287082", 1111111109: "081804", 2000000000: "279037"} { // RFC 6238, appendix B
		if got := code([]byte("12345678901234567890"), at/codeStep); got != want {
			t.Errorf("code at %d = %s, want %s", at, got, want)
		}
	}
}

func TestDoor(t *testing.T) {
	for _, bad := range [][2]string{{"short", key}, {password, ""}, {password, "GEZDGNBV"}, {password, "not base32!"}, {"", ""}} {
		if _, err := newDoor(bad[0], bad[1]); err == nil {
			t.Errorf("newDoor(%q, %q) opened", bad[0], bad[1])
		}
	}
	d, err := newDoor(password, key)
	if err != nil {
		t.Fatal(err)
	}
	now := time.Unix(2000000000, 0)
	if d.open(user, "wrong", "279037", now) != "" || d.open("root", password, "279037", now) != "" || d.open("", password, "279037", now) != "" || d.open(user, password, "000000", now) != "" || d.open(user, password, "", now) != "" {
		t.Error("a wrong name, password or code opened the door")
	}
	if d.open(user, password, "279037", now) == "" {
		t.Error("the right ones did not, after wrong tries")
	}
	if d.open(user, password, "279037", now) != "" {
		t.Error("a code opened it twice")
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
	h, err := New(match.NewHub(db.Record, nil), db, &cosmetics.Catalog{Packs: []cosmetics.Pack{{ID: "pearls_100", Pearls: 100}}}, password, key)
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
	b.post(401, "/admin/login", url.Values{"user": {user}, "password": {password}, "code": {"1"}})
	b.post(200, "/admin/login", url.Values{"user": {user}, "password": {password}, "code": {code([]byte("12345678901234567890"), time.Now().Unix()/codeStep)}})

	// A form from another site does nothing.
	q, _ := http.NewRequest("POST", srv.URL+"/admin/players/"+bad+"/ban", strings.NewReader("on=1"))
	q.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	q.Header.Set("Sec-Fetch-Site", "cross-site")
	res, err := b.http.Do(q)
	b.read(403, "a foreign form", res, err)

	page := b.get(200, "/admin/")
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
	for range 3 {
		b.post(401, "/admin/login", url.Values{"user": {user}, "password": {"wrong"}, "code": {"1"}})
	}
	b.post(429, "/admin/login", url.Values{"user": {user}, "password": {password}, "code": {"1"}})
}
