package match

import (
	"errors"
	"slices"
	"testing"
	"testing/synctest"
	"time"

	"github.com/berkanyldrim/flap-trap/server/internal/duel"
	"github.com/berkanyldrim/flap-trap/server/internal/league"
)

func newHub() *Hub {
	return NewHub(func(Ended) ([2]Outcome, error) {
		return [2]Outcome{{league.Rank{Points: 25}, 20, ""}, {league.Rank{Points: 5}, 8, ""}}, nil
	}, nil)
}

func open(t *testing.T, h *Hub) (*Room, <-chan Snapshot, <-chan Snapshot) {
	t.Helper()
	r, err := h.Open(Player{ID: "a", Name: "A"}, "")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := h.Join(r.Code(), Player{ID: "b", Name: "B"}); err != nil {
		t.Fatal(err)
	}
	a, _, err := r.Watch("a")
	if err != nil {
		t.Fatal(err)
	}
	b, _, err := r.Watch("b")
	if err != nil {
		t.Fatal(err)
	}
	return r, a, b
}

func TestFriendMatch(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, a, _ := open(t, h)
		id := [2]string{"a", "b"}
		var bales []int
		var kinds [2]duel.Kind // of this round and the last: they differ
		s := <-a
		for s.Phase != Finished {
			if s.Phase == Playing {
				if s.Boss == nil || slices.Contains(s.Moves[s.Turn], s.Boss.At) || s.Boss.Kind == kinds[1-s.Round%2] {
					t.Fatalf("boss %+v, moves %v", s.Boss, s.Moves)
				}
				kinds[s.Round%2] = s.Boss.Kind
				if bales == nil {
					bales = s.Bales
				}
				if len(bales) != 4 || !slices.Equal(bales, s.Bales) || !s.blocks(bales) {
					t.Fatalf("bales %v, before %v", s.Bales, bales)
				}
				if s.Last == nil && len(s.Items) != 1 {
					t.Fatalf("a round starts with %d items", len(s.Items))
				}
				if err := r.Move(id[1-s.Turn], s.Seq, s.Moves[s.Turn][0]); !errors.Is(err, ErrStale) {
					t.Fatalf("moved out of turn: %v", err)
				}
				if err := r.Move(id[s.Turn], s.Seq, s.Pos[s.Turn]); !errors.Is(err, ErrIllegal) {
					t.Fatalf("stayed in place: %v", err)
				}
				if err := r.Move(id[s.Turn], s.Seq, s.Moves[s.Turn][0]); err != nil {
					t.Fatal(err)
				}
				if err := r.Move(id[s.Turn], s.Seq, s.Moves[s.Turn][0]); !errors.Is(err, ErrStale) {
					t.Fatalf("double tap: %v", err)
				}
			}
			s = <-a // between rounds this waits for the next one
		}
		if s.Score[s.Result.Winner] != 2 || s.Round < 2 {
			t.Fatalf("finished with %+v", s)
		}
		time.Sleep(2 * afterEnd)
		synctest.Wait()
		if len(h.rooms) != 0 || len(h.player) != 0 {
			t.Fatal("the finished room was kept")
		}
		for range a { // hangs if the stream stays open
		}
	})
}

func TestAwayPlayerForfeits(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		r, a, _ := open(t, newHub())
		autos := 0
		for s := range a {
			if s.Last != nil && s.Last.Auto {
				autos++
				if s.Last.Seat != 1 {
					t.Fatal("moved for the wrong player")
				}
			}
			if s.Phase == Finished {
				if s.Result.Reason == "forfeit" && s.Result.Winner != 0 { // the boss may still catch the one who plays
					t.Fatalf("result %+v", s.Result)
				}
				if s.Result.Reason == "forfeit" && autos < maxMissed-1 {
					t.Fatalf("forfeit after %d turns", autos)
				}
				return
			}
			if s.Phase == Playing && s.Turn == 0 {
				if err := r.Move("a", s.Seq, s.Moves[0][0]); err != nil {
					t.Fatal(err)
				}
			}
		}
		t.Fatal("the match never finished")
	})
}

func TestReconnectAndBusy(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, old, _ := open(t, h)
		<-old
		if s := <-old; s.Phase != Playing { // after the countdown
			t.Fatalf("%+v", s)
		}
		again, stop, err := r.Watch("a")
		if err != nil {
			t.Fatal(err)
		}
		if _, ok := <-old; ok {
			t.Fatal("two streams for one seat")
		}
		s := <-again
		s.Stamp()
		if s.Phase != Playing || s.MsLeft != TurnTime.Milliseconds() {
			t.Fatalf("after reconnecting: %+v", s)
		}
		stop()
		if _, _, err := r.Watch("stranger"); !errors.Is(err, ErrNotHere) {
			t.Fatal(err)
		}
		if _, err := h.Join(r.Code(), Player{ID: "c"}); !errors.Is(err, ErrFull) {
			t.Fatal(err)
		}
		if cur, err := h.Open(Player{ID: "a"}, duel.Easy); !errors.Is(err, ErrBusy) || cur != r {
			t.Fatal(err)
		}
		// a room nobody joined gives way to a new one, and expires by itself
		w1, _ := h.Open(Player{ID: "d"}, "")
		w2, err := h.Open(Player{ID: "d"}, "")
		if err != nil || w1 == w2 {
			t.Fatal(err)
		}
		synctest.Wait()
		if _, err := h.Room(w1.Code()); !errors.Is(err, ErrNoRoom) {
			t.Fatal(err)
		}
		h.mu.Lock()
		cur := h.player["d"]
		h.mu.Unlock()
		if cur != w2 {
			t.Fatal("closing the old room forgot the new one")
		}
		time.Sleep(joinWait + time.Second)
		synctest.Wait()
		if len(h.rooms) != 0 {
			t.Fatal("rooms were kept")
		}
	})
}

func TestRankedSeek(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		ghost, _ := h.Seek(Player{ID: "ghost"}, Ranked)
		_, stop, _ := ghost.Watch("ghost")
		stop() // closed the app while waiting
		r, err := h.Seek(Player{ID: "a"}, Ranked)
		if err != nil || r == ghost {
			t.Fatal("matched with someone who left", err)
		}
		a, _, _ := r.Watch("a")
		time.Sleep(5 * seekWait) // a ranked match never gets a bot
		if s := <-a; s.Phase != Waiting {
			t.Fatalf("%+v", s)
		}
		if other, _ := h.Seek(Player{ID: "x"}, Online); other == r {
			t.Fatal("an online player joined a ranked room")
		}
		if _, err := h.Join(r.Code(), Player{ID: "y"}); !errors.Is(err, ErrNoRoom) {
			t.Fatal("joined a ranked room by code", err)
		}
		if b, err := h.Seek(Player{ID: "b"}, Ranked); err != nil || b != r {
			t.Fatal(err)
		}
		time.Sleep(startWait)
		synctest.Wait()
		if s := <-a; s.Phase != Playing || s.Boss != nil || len(s.Items) != 0 {
			t.Fatalf("a boss or an item in a ranked match: %+v", s)
		}
		if err := h.Leave(r.Code(), "a"); err != nil {
			t.Fatal(err)
		}
		synctest.Wait()
		s := <-a
		if s.Phase != Finished || s.Result.Winner != 1 || s.Result.Reason != "forfeit" || s.Result.Ranks == nil || s.Result.Ranks[1].Points != 25 || *s.Result.Earned != [2]int{8, 20} {
			t.Fatalf("%+v %+v", s, s.Result)
		}
		if again, err := h.Seek(Player{ID: "a"}, Ranked); err != nil || again == r {
			t.Fatal("cannot play again at once", err)
		}
		if mine, err := h.Seek(Player{ID: "a"}, Ranked); err != nil || len(mine.players) != 1 {
			t.Fatal("matched with themselves", err)
		}
		time.Sleep(time.Hour)
		synctest.Wait()
		if len(h.rooms)+len(h.player)+len(h.queue[Ranked]) != 0 {
			t.Fatal("rooms were kept", h.rooms, h.player, h.queue)
		}
	})
}

func TestOnlineSeekGetsBot(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, _ := h.Seek(Player{ID: "a"}, Online)
		a, _, _ := r.Watch("a")
		time.Sleep(seekWait + time.Millisecond)
		if s := <-a; s.Phase != Starting || s.MsLeft != 0 || len(s.Players) != 2 || s.Round != 0 {
			t.Fatalf("no countdown: %+v", s)
		}
		time.Sleep(startWait)
		if s := <-a; s.Phase != Playing || s.Players[1].Bot == "" {
			t.Fatalf("%+v", s)
		}
		if other, _ := h.Seek(Player{ID: "b"}, Online); other == r {
			t.Fatal("joined a full room")
		}
		h.Leave(r.Code(), "a")
		synctest.Wait()
		if s := <-a; s.Result == nil || s.Result.Earned == nil || s.Result.Ranks != nil {
			t.Fatalf("%+v", s.Result)
		}
	})
}

func (s Snapshot) blocks(cells []int) bool {
	return !slices.ContainsFunc(cells, func(c int) bool { return !slices.Contains(s.Blocked, c) })
}

// A fault in one match closes it and leaves the server up.
func TestBrokenMatchCloses(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, err := h.Open(Player{ID: "a"}, duel.Easy)
		if err != nil {
			t.Fatal(err)
		}
		r.mu.Lock()
		r.changed(time.Second, func() { panic("broken") })
		r.mu.Unlock()
		time.Sleep(2 * time.Second)
		synctest.Wait()
		if _, err := h.Room(r.Code()); err != ErrNoRoom {
			t.Fatal(err)
		}
	})
}

// The host sends the invite from another app: the match waits for them.
func TestFriendWaitsForAwayHost(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, _ := h.Open(Player{ID: "a"}, "")
		_, stop, _ := r.Watch("a")
		stop()
		join := func(id string) error { _, err := h.Join(r.Code(), Player{ID: id}); return err }
		if err := join("b"); err != nil {
			t.Fatal(err)
		}
		b, _, _ := r.Watch("b")
		time.Sleep(time.Minute)
		if s := <-b; s.Phase != Waiting || len(s.Players) != 2 {
			t.Fatalf("%+v", s)
		}
		if err := join("c"); !errors.Is(err, ErrFull) {
			t.Fatal(err)
		}
		// the guest gives up, which leaves the room to the host, and comes back
		if err := h.Leave(r.Code(), "b"); err != nil {
			t.Fatal(err)
		}
		if other, err := h.Open(Player{ID: "b"}, ""); err != nil || other == r {
			t.Fatal(err)
		}
		if err := join("b"); err != nil {
			t.Fatal(err)
		}
		_, gone, _ := r.Watch("b")
		gone()
		a, _, _ := r.Watch("a")
		if s := <-a; s.Phase != Waiting {
			t.Fatalf("started without the guest: %+v", s)
		}
		r.Watch("b")
		if s := <-a; s.Phase != Starting {
			t.Fatalf("%+v", s)
		}
		h.Leave(r.Code(), "a")
		time.Sleep(joinWait + afterEnd)
		synctest.Wait()
		if len(h.rooms) != 0 || len(h.player) != 0 {
			t.Fatal("something was kept")
		}
	})
}

func TestCallsAwayPlayers(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		rung := make(chan string, 10)
		h.Call = func(player, rival, room string, why Call) { rung <- player + " " + rival + " " + string(why) }
		calls := func() (got []string) {
			synctest.Wait()
			for len(rung) > 0 {
				got = append(got, <-rung)
			}
			return got
		}
		r, _ := h.Open(Player{ID: "a", Name: "A"}, "")
		_, stop, _ := r.Watch("a")
		if _, err := h.Join(r.Code(), Player{ID: "b", Name: "B"}); err != nil {
			t.Fatal(err)
		}
		r.Watch("b")
		stop()
		r.Watch("b")
		if got := calls(); len(got) != 0 {
			t.Fatalf("the match had begun, but %v", got)
		}
		for range 4 { // the clock plays for both
			time.Sleep(TurnTime + grace)
		}
		if got := calls(); !slices.Equal(got, []string{"a B your_turn"}) {
			t.Fatal(got)
		}
		h.Leave(r.Code(), "b")
		time.Sleep(joinWait)

		r, _ = h.Open(Player{ID: "a", Name: "A"}, "")
		_, stop, _ = r.Watch("a")
		stop()
		for range 2 { // a guest who goes in and out does not ring twice
			if _, err := h.Join(r.Code(), Player{ID: "b", Name: "B"}); err != nil {
				t.Fatal(err)
			}
			r.Watch("b")
			h.Leave(r.Code(), "b")
		}
		if got := calls(); !slices.Equal(got, []string{"a B arrived"}) {
			t.Fatal(got)
		}
		h.Leave(r.Code(), "a")
		time.Sleep(joinWait)
	})
}

func TestBackToOwnMatchByCode(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		h := newHub()
		r, _ := h.Seek(Player{ID: "a"}, Ranked)
		r.Watch("a")
		h.Seek(Player{ID: "b"}, Ranked)
		if back, err := h.Join(r.Code(), Player{ID: "a"}); err != nil || back != r {
			t.Fatalf("a player of the match: %v", err)
		}
		if _, err := h.Join(r.Code(), Player{ID: "c"}); !errors.Is(err, ErrNoRoom) {
			t.Fatalf("a stranger: %v", err)
		}
		h.Leave(r.Code(), "a")
		time.Sleep(joinWait)
	})
}

func TestSaveTriesAgain(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		var got []Ended
		h := NewHub(func(m Ended) ([2]Outcome, error) {
			if got = append(got, m); len(got) < 4 {
				return [2]Outcome{}, errors.New("no database")
			}
			return [2]Outcome{{Unpaid: Short}}, nil
		}, nil)
		r, a, _ := open(t, h)
		h.Leave(r.Code(), "b")
		time.Sleep(10 * time.Second)
		synctest.Wait()
		if len(got) != 4 || got[0] != got[3] || got[0].ID == "" || !got[0].Short || got[0].Winner != "a" {
			t.Fatalf("%+v", got)
		}
		if s := <-a; s.Result.Unpaid != Short || s.Result.Earned == nil {
			t.Fatalf("%+v", s.Result)
		}
	})
}
