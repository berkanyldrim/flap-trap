package api

import (
	"context"
	"strings"
	"testing"
	"time"

	"github.com/berkanyldrim/noobducky/server/internal/push"
)

type sent struct {
	phone string
	push.Message
}

// tower is a push service that keeps what it is sent, and does not know the phone "gone…".
type tower chan sent

func (w tower) Send(_ context.Context, phone string, m push.Message) error {
	w <- sent{phone, m}
	if strings.HasPrefix(phone, "gone") {
		return push.ErrGone
	}
	return nil
}

func TestNotices(t *testing.T) {
	box, android := make(inbox, 10), make(tower, 10)
	srv, _ := serve(t, Config{Mail: box, Push: map[string]push.Sender{"android": android}})
	ann, bob := signUp(t, srv.URL, box, "Ann"), signUp(t, srv.URL, box, "Bob")
	phone, gone := strings.Repeat("a", 30), strings.Repeat("gone", 8)

	ann.send(400, "PUT", "/v1/phone", obj{"platform": "ios", "token": "../../3/device/x"})
	ann.send(400, "PUT", "/v1/phone", obj{"platform": "web", "token": phone})
	client{t: t, base: srv.URL}.send(401, "PUT", "/v1/phone", obj{"platform": "android", "token": phone})

	// visit makes Ann open a room and leave the app, and Bob come in; it returns what Ann's phones got.
	visit := func() (got []sent) {
		t.Helper()
		code := ann.call(200, "/v1/rooms", obj{"mode": "friend"})["code"].(string)
		ann.do("GET", "/v1/rooms/"+code+"/stream", nil).Body.Close()
		time.Sleep(100 * time.Millisecond) // the server notices
		bob.call(200, "/v1/rooms/"+code+"/join", nil)
		bob.do("GET", "/v1/rooms/"+code+"/stream", nil).Body.Close()
		for {
			select {
			case s := <-android:
				if s.Room != code || !strings.HasPrefix(s.Body, "Bob ") {
					t.Fatalf("notice %+v", s)
				}
				got = append(got, s)
			case <-time.After(300 * time.Millisecond):
				ann.call(204, "/v1/rooms/"+code+"/leave", nil)
				return got
			}
		}
	}
	bob.send(204, "PUT", "/v1/phone", obj{"platform": "android", "token": phone})
	ann.send(204, "PUT", "/v1/phone", obj{"platform": "android", "token": phone}) // the phone changes hands
	if got := visit(); len(got) != 1 || got[0].phone != phone {
		t.Fatalf("got %+v", got)
	}
	ann.send(204, "PUT", "/v1/phone", obj{"platform": "android", "token": gone})
	if got := visit(); len(got) != 1 || got[0].phone != gone {
		t.Fatalf("got %+v", got)
	}
	if got := visit(); len(got) != 0 {
		t.Fatalf("a phone without the game got %+v", got)
	}
}
