package api

import (
	"context"
	"net/url"
	"testing"

	"github.com/berkanyldrim/noobducky/server/internal/admob"
)

// believer takes the query's word for it, unless it says it is forged.
type believer struct{}

func (believer) Verify(_ context.Context, raw string) (admob.Reward, error) {
	q, _ := url.ParseQuery(raw)
	if q.Has("forged") {
		return admob.Reward{}, admob.ErrInvalid
	}
	return admob.Reward{AdUnit: q.Get("ad_unit"), UserID: q.Get("user_id"), TransactionID: q.Get("transaction_id")}, nil
}

func TestVideosPay(t *testing.T) {
	box := make(inbox, 10)
	srv, _ := serve(t, Config{Mail: box, Ads: Ads{Verifier: believer{}, Units: []string{"ca-app-pub-1/22"}, Publisher: "pub-1"}})
	ann := signUp(t, srv.URL, box, "Ann")
	shown := func() (obj, any) {
		me := ann.send(200, "GET", "/v1/me", nil)
		return me["ads"].(obj), me["crumbs"]
	}
	ads, _ := shown()
	if ads["every"] != 5.0 || ads["reward"] != 25.0 || ads["left"] != 5.0 {
		t.Fatalf("offer %v", ads)
	}
	google := func(want int, unit, user, video string) {
		t.Helper()
		if res := ann.do("GET", "/admob/ssv?"+url.Values{"ad_unit": {unit}, "user_id": {user}, "transaction_id": {video}}.Encode(), nil); res.StatusCode != want {
			t.Fatalf("callback = %d, want %d", res.StatusCode, want)
		}
	}
	me := ads["user"].(string)
	google(200, "22", me, "v1")
	google(200, "22", me, "v1")     // told twice
	google(200, "33", me, "v2")     // another publisher's unit
	google(200, "22", "", "v3")     // AdMob's test call
	google(200, "22", "gone", "v4") // a deleted player
	if res := ann.do("GET", "/admob/ssv?forged=1&ad_unit=22&transaction_id=v5&user_id="+me, nil); res.StatusCode != 403 {
		t.Fatalf("forged callback = %d", res.StatusCode)
	}
	if ads, crumbs := shown(); ads["left"] != 4.0 || crumbs != 25.0 {
		t.Fatalf("after one video: %v, %v crumbs", ads, crumbs)
	}
	for _, v := range []string{"a", "b", "c", "d", "e", "f"} {
		google(200, "22", me, v)
	}
	if ads, crumbs := shown(); ads["left"] != nil || crumbs != 125.0 {
		t.Fatalf("after the day's last: %v, %v crumbs", ads, crumbs)
	}
	if res := ann.do("GET", "/app-ads.txt", nil); res.StatusCode != 200 {
		t.Fatalf("app-ads.txt = %d", res.StatusCode)
	}
}

func TestNoVideosWithoutUnits(t *testing.T) {
	box := make(inbox, 10)
	srv, _ := serve(t, Config{Mail: box})
	ann := signUp(t, srv.URL, box, "Ann")
	if ads := ann.send(200, "GET", "/v1/me", nil)["ads"].(obj); ads["left"] != nil || ads["user"] != nil || ads["every"] != 5.0 {
		t.Fatalf("offer %v", ads)
	}
	if res := ann.do("GET", "/admob/ssv?ad_unit=&transaction_id=x", nil); res.StatusCode != 404 {
		t.Fatalf("callback = %d", res.StatusCode)
	}
}
