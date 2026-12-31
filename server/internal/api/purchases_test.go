package api

import (
	"context"
	"testing"

	"github.com/berkanyldrim/flap-trap/server/internal/purchase"
)

// till is an app store: its purchases by proof, all of one product.
type till map[string]purchase.Purchase

func (s till) Check(_ context.Context, product, proof string) (purchase.Purchase, error) {
	if p, ok := s[proof]; ok && product == "pearls_550" {
		return p, nil
	}
	return purchase.Purchase{}, purchase.ErrInvalid
}

func (s till) Refunded(context.Context, []string) ([]string, error) { return nil, nil }

func TestPearlsAreBought(t *testing.T) {
	box := make(inbox, 10)
	play := till{}
	srv, _ := serve(t, Config{Mail: box, Stores: map[string]purchase.Store{"google": play}})
	ann, bob := signUp(t, srv.URL, box, "Ann"), signUp(t, srv.URL, box, "Bob")
	me := ann.send(200, "GET", "/v1/me", nil)
	if s := me["stores"].([]any); len(s) != 1 || s[0] != "google" {
		t.Fatalf("stores %v", s)
	}
	play["token"] = purchase.Purchase{ID: "GPA.1", Account: me["account"].(string)}
	play["nobody"] = purchase.Purchase{ID: "GPA.2"}
	claim := func(product, proof string) obj { return obj{"store": "google", "product": product, "proof": proof} }
	for want, c := range map[string]obj{"not_for_sale": claim("pearls_9999", "token"), "bad_purchase": claim("pearls_1200", "token")} {
		if got := ann.call(422, "/v1/purchases", c); got["error"] != want {
			t.Fatalf("%v instead of %s", got, want)
		}
	}
	ann.call(422, "/v1/purchases", claim("pearls_550", "forged"))
	ann.call(422, "/v1/purchases", claim("pearls_550", ""))
	ann.call(409, "/v1/purchases", claim("pearls_550", "nobody"))
	ann.call(503, "/v1/purchases", obj{"store": "apple", "product": "pearls_550", "proof": "token"})
	bob.call(409, "/v1/purchases", claim("pearls_550", "token")) // Ann's
	for range 2 {                                                // the answer got lost: told again, paid once
		if got := ann.call(200, "/v1/purchases", claim("pearls_550", "token")); got["pearls"] != 550.0 {
			t.Fatalf("%v pearls", got["pearls"])
		}
	}

	// no more full-screen ads
	got := ann.call(200, "/v1/shop", obj{"slot": "ads", "id": "free"})
	if got["pearls"] != 250.0 || got["ads"].(obj)["every"] != 0.0 {
		t.Fatalf("ad-free: %v pearls, %v", got["pearls"], got["ads"])
	}
	ann.send(422, "PUT", "/v1/me", obj{"name": "Ann", "loadout": obj{"ads": "free"}}) // not something to wear
	bob.call(409, "/v1/shop", obj{"slot": "ads", "id": "free"})
}
