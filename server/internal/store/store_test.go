package store_test

import (
	"context"
	"errors"
	"fmt"
	"sync"
	"testing"
	"time"

	"github.com/berkanyldrim/flap-trap/server/internal/cosmetics"
	"github.com/berkanyldrim/flap-trap/server/internal/league"
	"github.com/berkanyldrim/flap-trap/server/internal/match"
	"github.com/berkanyldrim/flap-trap/server/internal/oidc"
	"github.com/berkanyldrim/flap-trap/server/internal/store"
	"github.com/berkanyldrim/flap-trap/server/internal/store/storetest"
)

func TestPlayers(t *testing.T) {
	s, db := storetest.NewURL(t)
	ctx := context.Background()
	if _, err := s.Player(ctx, "a"); !errors.Is(err, store.ErrNoPlayer) {
		t.Fatal(err)
	}
	for _, id := range []string{"a", "b"} {
		storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name) VALUES ($1, $1, $1, 'Ördek')`, id)
	}
	if err := s.Edit(ctx, "a", "Ann", cosmetics.Loadout{"hat": "straw"}); err != nil {
		t.Fatal(err)
	}
	if now, err := s.Record(match.Ended{ID: "first", Mode: match.Friend, Winner: "a", Loser: "b"}); err != nil || now[0].Rank.Points != 0 {
		t.Fatal(now, err)
	}
	if _, err := s.Record(match.Ended{ID: "first", Mode: match.Friend, Winner: "a", Loser: "b"}); err == nil {
		t.Fatal("one match counted twice")
	}
	// a and b beat each other at the same time: no deadlock, no lost update, and
	// no more than five matches a day count
	var wg sync.WaitGroup
	for i := range 20 {
		wg.Go(func() {
			w, l := "a", "b"
			if i%2 == 1 {
				w, l = l, w
			}
			if _, err := s.Record(match.Ended{ID: fmt.Sprint(i), Mode: match.Ranked, Winner: w, Loser: l}); err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	p, err := s.Player(ctx, "a")
	if err != nil || p.Name != "Ann" || p.Loadout["hat"] != "straw" || p.Played != 5 || len(p.Owned) != 0 {
		t.Fatalf("%+v %v", p, err)
	}
	b, err := s.Player(ctx, "b")
	if err != nil || b.Played != 5 || p.Won+b.Won != 5 {
		t.Fatalf("%+v %v", b, err)
	}
	if p.League+b.League+p.Points+b.Points == 0 { // four wins in a row end in the next league with 0 points
		t.Fatal("ranked wins gave no points")
	}
	storetest.Exec(t, db, `UPDATE players SET league = 1, points = 0 WHERE id = 'b'`)
	storetest.Exec(t, db, `UPDATE players SET league = 0, points = 95 WHERE id = 'a'`)
	storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name) VALUES ('new', 'new', 'new', 'New')`)
	top, err := s.Top(ctx, 10)
	if err != nil || len(top) != 2 || top[0].ID != "b" || top[1].Place != 2 {
		t.Fatalf("%+v %v", top, err)
	}
	if p, err := s.Player(ctx, "new"); err != nil || p.Place != 3 {
		t.Fatalf("%+v %v", p, err)
	}
}

func TestHistory(t *testing.T) {
	s, db := storetest.NewURL(t)
	ctx := t.Context()
	for _, id := range []string{"a", "b"} {
		storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name) VALUES ($1, upper($1), $1, $1)`, id)
	}
	if h, err := s.History(ctx, "a", 10); err != nil || h == nil || len(h) != 0 { // [] in JSON, not null
		t.Fatal(h, err)
	}
	for i, m := range []match.Ended{{Mode: match.Ranked, Winner: "a", Loser: "b"}, {Mode: match.Online, Loser: "a"}, {Mode: match.Online, Winner: "a"}} {
		m.ID = fmt.Sprint(i)
		if _, err := s.Record(m); err != nil {
			t.Fatal(err)
		}
	}
	h, err := s.History(ctx, "a", 10)
	if err != nil || len(h) != 3 || !h[0].Won || h[0].Rival != "" || h[1].Won || h[1].Rival != "" || !h[2].Won || h[2].Rival != "B" || h[2].Mode != match.Ranked || h[2].At == 0 {
		t.Fatalf("%+v %v", h, err)
	}
	if h, err := s.History(ctx, "b", 10); err != nil || len(h) != 1 || h[0].Won || h[0].Rival != "A" {
		t.Fatalf("%+v %v", h, err)
	}
	if h, err := s.History(ctx, "a", 2); err != nil || len(h) != 2 {
		t.Fatalf("%+v %v", h, err)
	}
	if c, err := s.Counts(ctx); err != nil || c.Matches != 1 { // between people
		t.Fatalf("%+v %v", c, err)
	}
}

// Two phones sign in with the same new Google account at once.
func TestSignInRace(t *testing.T) {
	s, ctx := storetest.New(t), context.Background()
	who := oidc.Identity{Subject: "1", Email: "a@example.com", EmailVerified: true}
	var players sync.Map
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() {
			token, err := s.SignIn(ctx, "google", who, store.NewPlayer{Username: "Ann", Name: "Ann"})
			if err != nil {
				t.Error(err)
				return
			}
			id, err := s.Session(ctx, token)
			if err != nil {
				t.Error(err)
			}
			players.Store(id, true)
		})
	}
	wg.Wait()
	n := 0
	players.Range(func(any, any) bool { n++; return true })
	if n != 1 {
		t.Fatalf("%d accounts", n)
	}
}

func TestSessionsExpire(t *testing.T) {
	s, db := storetest.NewURL(t)
	ctx := context.Background()
	token, err := s.SignIn(ctx, "google", oidc.Identity{Subject: "1"}, store.NewPlayer{Username: "Ann", Name: "Ann"})
	if err != nil {
		t.Fatal(err)
	}
	storetest.Exec(t, db, `UPDATE sessions SET used_at = now() - interval '59 days'`)
	for range 2 { // the first use makes it fresh
		if _, err := s.Session(ctx, token); err != nil {
			t.Fatal(err)
		}
		storetest.Exec(t, db, `UPDATE sessions SET used_at = used_at - interval '58 days'`)
	}
	storetest.Exec(t, db, `UPDATE sessions SET used_at = now() - interval '61 days'`)
	if _, err := s.Session(ctx, token); !errors.Is(err, store.ErrNoPlayer) {
		t.Fatal(err)
	}
}

func TestPlaceMatchesTheLeaderboard(t *testing.T) {
	s, url := storetest.NewURL(t)
	storetest.Exec(t, url, `INSERT INTO players (id, username, username_key, name, league, points, played, won)
		SELECT 'p' || i, 'u' || i, 'u' || i, 'x', i % 3, i % 7, 5, i % 2 FROM generate_series(1, 90) i`)
	top, err := s.Top(t.Context(), 100)
	if err != nil || len(top) != 90 {
		t.Fatal(len(top), err)
	}
	for _, want := range top {
		if p, err := s.Player(t.Context(), want.ID); err != nil || p.Place != want.Place {
			t.Fatalf("%s is %d, the leaderboard says %d (%v)", p.ID, p.Place, want.Place, err)
		}
	}
	s.Fresh = time.Hour // the others' scores are old, one's own is not
	storetest.Exec(t, url, `UPDATE players SET league = 4 WHERE id = $1`, top[80].ID)
	if p, err := s.Player(t.Context(), top[80].ID); err != nil || p.Place != 1 {
		t.Fatal(p.Place, err)
	}
}

func TestWallet(t *testing.T) {
	s, db := storetest.NewURL(t)
	s.Earn = cosmetics.Earn{Win: 20, Loss: 8, Day: 50}
	for _, id := range []string{"a", "b"} {
		storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name) VALUES ($1, $1, $1, 'x')`, id)
	}
	game := 0
	play := func(winner, loser string, forfeit bool, want ...int) {
		t.Helper()
		game++
		out, err := s.Record(match.Ended{ID: fmt.Sprint(game), Mode: match.Online, Winner: winner, Loser: loser, Forfeit: forfeit})
		if err != nil || out[0].Earned != want[0] || out[1].Earned != want[1] {
			t.Fatal(out, err)
		}
	}
	purse := func(id string) store.Player {
		t.Helper()
		p, err := s.Player(t.Context(), id)
		if err != nil {
			t.Fatal(err)
		}
		return p
	}
	play("a", "b", false, 20, 8)
	play("a", "b", true, 20, 0)
	if p := purse("a"); p.Crumbs != 40 || p.Played != 2 {
		t.Fatalf("%+v", p)
	}
	play("a", "", false, 10, 0) // the day's limit
	play("a", "", false, 0, 0)
	if p := purse("a"); p.Crumbs != 50 || p.Played != 2 {
		t.Fatalf("a bot match changed the record: %+v", p)
	}
	storetest.Exec(t, db, `UPDATE wallet_entries SET created_at = now() - interval '25 hours'`)
	play("a", "", false, 20, 0)

	// the same item many times at once is paid for once
	pink := cosmetics.Item{Ref: cosmetics.Ref{Slot: "color", ID: "pink"}, Price: 60, Currency: cosmetics.Crumbs}
	var wg sync.WaitGroup
	for range 10 {
		wg.Go(func() {
			if err := s.Buy(t.Context(), "a", pink); err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	if p := purse("a"); p.Crumbs != 10 || len(p.Owned) != 1 {
		t.Fatalf("%+v", p)
	}
	for _, it := range []cosmetics.Item{{Ref: cosmetics.Ref{Slot: "color", ID: "mint"}, Price: 11, Currency: cosmetics.Crumbs},
		{Ref: cosmetics.Ref{Slot: "versus", ID: "royal"}, Price: 1, Currency: cosmetics.Pearls}} {
		if err := s.Buy(t.Context(), "a", it); !errors.Is(err, store.ErrPoor) {
			t.Fatal("bought without the money", err)
		}
	}
	if p := purse("a"); p.Crumbs != 10 || len(p.Owned) != 1 {
		t.Fatalf("a refused purchase left something: %+v", p)
	}
	// 70 earned, 60 spent
	storetest.Exec(t, db, `DO $$ BEGIN ASSERT (SELECT sum(amount) FROM wallet_entries WHERE player_id = 'a') = 10; END $$`)
}

func TestPurchases(t *testing.T) {
	s, db := storetest.NewURL(t)
	ctx := t.Context()
	for _, id := range []string{"a", "b"} {
		storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name) VALUES ($1, $1, $1, 'x')`, id)
	}
	pearls := func(want int) {
		t.Helper()
		if p, err := s.Player(ctx, "a"); err != nil || p.Pearls != want {
			t.Fatalf("%d pearls, want %d (%v)", p.Pearls, want, err)
		}
	}
	atOnce := func(do func() error) {
		t.Helper()
		var wg sync.WaitGroup
		for range 10 {
			wg.Go(func() {
				if err := do(); err != nil {
					t.Error(err)
				}
			})
		}
		wg.Wait()
	}
	atOnce(func() error { return s.Credit(ctx, "a", "google", "GPA.1", 100) })
	pearls(100)
	if err := s.Credit(ctx, "b", "google", "GPA.1", 100); !errors.Is(err, store.ErrNotYours) {
		t.Fatal("one purchase paid two players", err)
	}
	if err := s.Credit(ctx, "a", "apple", "7", 250); err != nil {
		t.Fatal(err)
	}
	if ids, err := s.Purchases(ctx, "google"); err != nil || len(ids) != 1 || ids[0] != "GPA.1" {
		t.Fatal(ids, err)
	}
	if err := s.Buy(ctx, "a", cosmetics.Item{Ref: cosmetics.AdFree, Price: 300, Currency: cosmetics.Pearls}); err != nil {
		t.Fatal(err)
	}
	// spent, then refunded: a debt that the next purchase pays off
	atOnce(func() error { return s.Refund(ctx, "google", "GPA.1") })
	pearls(-50)
	if ids, err := s.Purchases(ctx, "google"); err != nil || len(ids) != 0 {
		t.Fatal(ids, err)
	}
	if err := s.Refund(ctx, "google", "never here"); err != nil {
		t.Fatal(err)
	}
	if err := s.Credit(ctx, "a", "apple", "8", 20); err != nil {
		t.Fatal(err)
	}
	pearls(-30)
	if err := s.Credit(ctx, "a", "google", "GPA.1", 100); err != nil { // told of the refunded one again
		t.Fatal(err)
	}
	pearls(-30)
}

// A rival who gives up at once loses points, but lifts nobody.
func TestShortMatch(t *testing.T) {
	s, db := storetest.NewURL(t)
	s.Earn = cosmetics.Earn{Win: 20, Loss: 8, Day: 300}
	storetest.Exec(t, db, `INSERT INTO players (id, username, username_key, name, points) VALUES ('a', 'a', 'a', 'x', 50), ('b', 'b', 'b', 'x', 50)`)
	out, err := s.Record(match.Ended{ID: "1", Mode: match.Ranked, Winner: "a", Loser: "b", Forfeit: true, Short: true})
	if err != nil || out[0] != (match.Outcome{Rank: league.Standing{Points: 50}.Rank(), Unpaid: match.Short}) || out[1].Rank.Points != 30 || out[1].Earned != 0 {
		t.Fatal(out, err)
	}
	if a, err := s.Player(t.Context(), "a"); err != nil || a.Won != 0 || a.Crumbs != 0 {
		t.Fatalf("%+v %v", a, err)
	}
}
