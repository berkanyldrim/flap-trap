package api

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"regexp"
	"time"

	"github.com/berkanyldrim/flap-trap/server/internal/match"
	"github.com/berkanyldrim/flap-trap/server/internal/push"
	"github.com/berkanyldrim/flap-trap/server/internal/store"
)

/* ---- notices on the phone ---- */

// phones is what an address looks like on each platform. Apple's ends up in a path.
var phones = map[string]*regexp.Regexp{
	"android": regexp.MustCompile(`^[A-Za-z0-9_:-]{20,1000}$`),
	"ios":     regexp.MustCompile(`^[0-9a-f]{64,200}$`),
}

// phone remembers where to send the notices of the session that asks.
func (s *server) phone(w http.ResponseWriter, r *http.Request, _ string) {
	var q struct {
		Platform string `json:"platform"`
		Token    string `json:"token"`
	}
	if !read(w, r, &q) {
		return
	}
	if rule := phones[q.Platform]; rule == nil || !rule.MatchString(q.Token) {
		reply(w, 400, failure{Error: "bad_request"})
		return
	}
	done(w, s.players.SetPhone(r.Context(), bearer(r), store.Phone{Platform: q.Platform, Token: q.Token}))
}

// call tells a player who is not in the app that the match needs them. It is the hub's Call.
func (s *server) call(id, rival, room string, why match.Call) {
	m := push.Message{Title: "Arkadaşın geldi!", Body: rival + " odanda seni bekliyor. Dön, maç başlasın.", Room: room, Life: 10 * time.Minute}
	if why == match.YourTurn {
		m = push.Message{Title: "Sıra sende!", Body: rival + " ile maçın sürüyor. Dönmezsen maçı kaybedersin.", Room: room, Life: 30 * time.Second}
	}
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	to, err := s.players.Phones(ctx, id)
	if err != nil {
		slog.Error("notice not sent", "err", err)
		return
	}
	for _, p := range to {
		by := s.Push[p.Platform]
		if by == nil {
			continue
		}
		err := by.Send(ctx, p.Token, m)
		if errors.Is(err, push.ErrGone) {
			err = s.players.ForgetPhone(ctx, p)
		}
		if err != nil {
			slog.Error("notice not sent", "platform", p.Platform, "err", err)
		}
	}
}
