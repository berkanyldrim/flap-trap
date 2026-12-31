package api

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"slices"
	"strings"

	"github.com/berkanyldrim/noobducky/server/internal/admob"
	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
	"github.com/berkanyldrim/noobducky/server/internal/store"
)

// Ads is the game's AdMob account. Without units nobody is offered a video.
type Ads struct {
	Verifier interface {
		Verify(ctx context.Context, rawQuery string) (admob.Reward, error)
	}
	Units     []string // the rewarded ones, ca-app-pub-…/…
	Publisher string   // pub-…, for app-ads.txt
}

// ads is what the app needs to know to show ads.
type ads struct {
	Every  int    `json:"every"`            // matches between full-screen ads, 0 for none
	Reward int    `json:"reward,omitempty"` // crumbs for a video
	Left   int    `json:"left,omitempty"`   // videos that still pay today
	User   string `json:"user,omitempty"`   // whom Google should name when it calls adWatched
}

func (s *server) adsFor(p store.Player) ads {
	a := ads{Every: s.looks.Ads.Every}
	if slices.Contains(p.Owned, cosmetics.AdFree) {
		a.Every = 0
	}
	if len(s.Ads.Units) > 0 {
		a.Reward, a.Left, a.User = s.looks.Ads.Reward, max(0, s.looks.Ads.Day-p.Videos), p.ID
	}
	return a
}

// adWatched is called by Google when a player has watched a video to its end.
// Whatever Google signed gets a 200, even if it pays nothing, or Google would
// send it again. All publishers' calls carry the same signature, so only our
// own units count.
func (s *server) adWatched(w http.ResponseWriter, r *http.Request) {
	reward, err := s.Ads.Verifier.Verify(r.Context(), r.URL.RawQuery)
	if errors.Is(err, admob.ErrInvalid) {
		slog.Warn("ad callback refused", "err", err)
		reply(w, 403, failure{Error: "bad_signature"})
		return
	}
	if err != nil {
		slog.Error("ad callback not checked", "err", err)
		reply(w, 503, failure{Error: "try_again"})
		return
	}
	ours := false
	for _, u := range s.Ads.Units {
		ours = ours || unitNumber(u) == unitNumber(reward.AdUnit)
	}
	if ours && reward.UserID != "" { // AdMob's own test call names nobody
		paid, err := s.players.RewardVideo(r.Context(), reward.UserID, reward.TransactionID, s.looks.Ads)
		if err != nil && !errors.Is(err, store.ErrNoPlayer) {
			slog.Error("ad reward failed", "transaction", reward.TransactionID, "err", err)
			reply(w, 503, failure{Error: "try_again"})
			return
		}
		slog.Info("ad watched", "transaction", reward.TransactionID, "paid", paid)
	}
	w.WriteHeader(http.StatusOK)
}

// unitNumber is how a callback names a unit: what follows the slash.
func unitNumber(unit string) string { return unit[strings.LastIndex(unit, "/")+1:] }

// appAds tells ad buyers that our ads are sold by our account.
func (s *server) appAds(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "text/plain; charset=utf-8")
	w.Write([]byte("google.com, " + s.Ads.Publisher + ", DIRECT, f08c47fec0942fa0\n"))
}
