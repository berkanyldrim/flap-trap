// Package admin is the operator's panel on /admin/: reported chats, players
// and money. Plain HTML pages in Turkish, the operator's language.
package admin

import (
	"bytes"
	"crypto/rand"
	"embed"
	"errors"
	"html/template"
	"log/slog"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
	"github.com/berkanyldrim/noobducky/server/internal/match"
	"github.com/berkanyldrim/noobducky/server/internal/store"
)

//go:embed pages
var files embed.FS

const maxGift = 10_000 // at once, so that a slip of the finger stays small

// turkey has had no summer time since 2016, and the server's image has no time zones.
var turkey = time.FixedZone("TRT", 3*60*60)

type panel struct {
	door  *door
	hub   *match.Hub
	db    *store.Store
	looks *cosmetics.Catalog
	pages map[string]*template.Template
}

// notes are what the panel says after it did something, by the n in the address.
var notes = map[string]string{
	"muted": "Sohbeti kapatıldı. Sonraki maçından itibaren yazamaz.", "unmuted": "Sohbeti açıldı.",
	"banned": "Hesap kapatıldı ve her cihazdan çıkarıldı.", "unbanned": "Hesap yeniden açıldı.",
	"closed": "Şikâyet kapatıldı.", "gift": "Bakiye değişti.",
	"poor": "Bakiye değişmedi: oyuncunun o kadar parası yok.", "amount": "Bakiye değişmedi: 0 dışında, en çok 10.000 olan bir sayı yaz.",
}

// New builds the panel.
func New(hub *match.Hub, db *store.Store, looks *cosmetics.Catalog, password string) (http.Handler, error) {
	d, err := newDoor(password)
	if err != nil {
		return nil, err
	}
	p := &panel{door: d, hub: hub, db: db, looks: looks, pages: map[string]*template.Template{}}
	words := template.FuncMap{
		"day":    func(t time.Time) string { return t.In(turkey).Format("02.01.2006") },
		"time":   func(t time.Time) string { return t.In(turkey).Format("02.01.2006 15:04") },
		"league": func(i int) string { return [...]string{"Bronz", "Gümüş", "Altın", "Platin", "Elmas"}[i] },
		"money":  money, "why": why,
	}
	for _, name := range []string{"login", "setup", "today", "players", "player", "till"} {
		p.pages[name] = template.Must(template.New("layout.html").Funcs(words).ParseFS(files, "pages/layout.html", "pages/"+name+".html"))
	}
	in := http.NewServeMux()
	in.HandleFunc("GET /admin/{$}", p.today)
	in.HandleFunc("GET /admin/players", p.players)
	in.HandleFunc("GET /admin/players/{id}", p.player)
	in.HandleFunc("POST /admin/players/{id}/mute", p.mute)
	in.HandleFunc("POST /admin/players/{id}/ban", p.ban)
	in.HandleFunc("POST /admin/players/{id}/gift", p.gift)
	in.HandleFunc("POST /admin/reports/{id}", p.judge)
	in.HandleFunc("GET /admin/till", p.till)
	in.HandleFunc("POST /admin/logout", p.logout)
	m := http.NewServeMux()
	m.HandleFunc("GET /admin/login", p.loginPage)
	m.HandleFunc("POST /admin/login", p.login)
	m.HandleFunc("GET /admin/setup", p.setup)
	m.HandleFunc("POST /admin/setup", p.setup)
	m.HandleFunc("/admin/", func(w http.ResponseWriter, r *http.Request) {
		if !d.inside(r) {
			http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
			return
		}
		in.ServeHTTP(w, r)
	})
	// Refuses forms that another site sends.
	guarded := http.NewCrossOriginProtection().Handler(m)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("Content-Security-Policy", "default-src 'none'; img-src 'self'; font-src 'self'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'")
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("X-Robots-Tag", "noindex")
		h.Set("Referrer-Policy", "same-origin")
		h.Set("Cache-Control", "no-store")
		r.Body = http.MaxBytesReader(w, r.Body, 4<<10)
		guarded.ServeHTTP(w, r)
	}), nil
}

func (p *panel) show(w http.ResponseWriter, r *http.Request, status int, page string, data any) {
	var b bytes.Buffer
	if err := p.pages[page].Execute(&b, map[string]any{"Page": page, "Note": notes[r.FormValue("n")], "Data": data}); err != nil {
		fail(w, err)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.WriteHeader(status)
	w.Write(b.Bytes())
}

func fail(w http.ResponseWriter, err error) {
	if errors.Is(err, store.ErrNoPlayer) {
		http.Error(w, "Böyle bir oyuncu yok, hesabını silmiş olabilir.", http.StatusNotFound)
		return
	}
	slog.Error("admin: request failed", "err", err)
	http.Error(w, "Bir şey ters gitti, tekrar dene. Ayrıntısı sunucunun kayıtlarında.", http.StatusInternalServerError)
}

func money(currency string) string {
	if currency == cosmetics.Pearls {
		return "İnci"
	}
	return "kırıntı"
}

// why puts the reason of a wallet entry into words.
func why(e store.Entry) string {
	shop, _, _ := strings.Cut(e.Source, ":")
	shop = map[string]string{"google": "Google Play", "apple": "App Store"}[shop]
	switch e.Reason {
	case "match":
		return "Maç"
	case "ad":
		return "Reklam videosu"
	case "buy":
		return "Mağaza: " + e.Source
	case "purchase":
		return "Satın alma, " + shop
	case "refund":
		return "İade, " + shop
	case "gift":
		return "Panelden"
	}
	return e.Reason
}

/* ---- pages ---- */

func (p *panel) today(w http.ResponseWriter, r *http.Request) {
	counts, err := p.db.Counts(r.Context())
	if err != nil {
		fail(w, err)
		return
	}
	reports, err := p.db.OpenReports(r.Context())
	if err != nil {
		fail(w, err)
		return
	}
	live, waiting := p.hub.Live()
	p.show(w, r, 200, "today", map[string]any{"Counts": counts, "Live": live, "Waiting": waiting, "Reports": reports})
}

func (p *panel) players(w http.ResponseWriter, r *http.Request) {
	q := strings.TrimSpace(r.FormValue("q"))
	list, err := p.db.Find(r.Context(), q)
	if err != nil {
		fail(w, err)
		return
	}
	p.show(w, r, 200, "players", map[string]any{"Q": q, "List": list})
}

func (p *panel) player(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	who, err := p.db.Found(r.Context(), id)
	var game store.Player
	if err == nil {
		game, err = p.db.Player(r.Context(), id)
	}
	var entries []store.Entry
	if err == nil {
		entries, err = p.db.Entries(r.Context(), id)
	}
	var reports []store.Report
	if err == nil {
		reports, err = p.db.ReportsAbout(r.Context(), id)
	}
	if err != nil {
		fail(w, err)
		return
	}
	p.show(w, r, 200, "player", map[string]any{"Who": who, "Game": game, "Entries": entries, "Reports": reports, "Form": rand.Text()})
}

func (p *panel) till(w http.ResponseWriter, r *http.Request) {
	list, err := p.db.Till(r.Context())
	if err != nil {
		fail(w, err)
		return
	}
	sold, err := p.db.Sold(r.Context())
	if err != nil {
		fail(w, err)
		return
	}
	p.show(w, r, 200, "till", map[string]any{"List": list, "Sold": sold, "Packs": p.looks.Packs})
}

/* ---- what the operator does ---- */

// back returns to a page with a note, so that loading it again repeats nothing.
func back(w http.ResponseWriter, r *http.Request, err error, page, note string) {
	if err != nil {
		fail(w, err)
		return
	}
	http.Redirect(w, r, page+"?n="+note, http.StatusSeeOther)
}

func (p *panel) mute(w http.ResponseWriter, r *http.Request) {
	id, on, note := r.PathValue("id"), r.PostFormValue("on") == "1", "unmuted"
	if on {
		note = "muted"
	}
	slog.Info("admin: "+note, "player", id)
	back(w, r, p.db.Mute(r.Context(), id, on), "/admin/players/"+id, note)
}

func (p *panel) ban(w http.ResponseWriter, r *http.Request) {
	id, on, note := r.PathValue("id"), r.PostFormValue("on") == "1", "unbanned"
	if on {
		note = "banned"
	}
	slog.Info("admin: "+note, "player", id)
	back(w, r, p.db.Ban(r.Context(), id, on), "/admin/players/"+id, note)
}

func (p *panel) gift(w http.ResponseWriter, r *http.Request) {
	id, currency, form := r.PathValue("id"), r.PostFormValue("currency"), r.PostFormValue("form")
	page := "/admin/players/" + id
	amount, err := strconv.Atoi(strings.TrimSpace(r.PostFormValue("amount")))
	if err != nil || amount == 0 || amount > maxGift || amount < -maxGift {
		back(w, r, nil, page, "amount")
		return
	}
	if form == "" || currency != cosmetics.Pearls && currency != cosmetics.Crumbs {
		http.Error(w, "Eksik form.", http.StatusBadRequest)
		return
	}
	err = p.db.Gift(r.Context(), id, currency, amount, form)
	if errors.Is(err, store.ErrPoor) {
		back(w, r, nil, page, "poor")
		return
	}
	slog.Info("admin: gift", "player", id, "currency", currency, "amount", amount, "err", err)
	back(w, r, err, page, "gift")
}

func (p *panel) judge(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		http.NotFound(w, r)
		return
	}
	mute, note := r.PostFormValue("mute") == "1", "closed"
	if mute {
		note = "muted"
	}
	slog.Info("admin: report closed", "report", id, "mute", mute)
	back(w, r, p.db.CloseReport(r.Context(), id, mute), "/admin/", note)
}
