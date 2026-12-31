// Package purchase asks Google Play and the App Store about what players
// bought there. The app only says which purchase it means; whether it is real,
// paid and not refunded is for the store to say.
package purchase

import (
	"context"
	"crypto/sha256"
	"errors"
	"fmt"
	"log/slog"
	"time"
)

// ErrInvalid is a purchase its store does not vouch for: unknown, unpaid,
// refunded, or of another app or product.
var ErrInvalid = errors.New("purchase: not a valid purchase")

// The names of the stores, in calls and in the ledger.
const (
	Google = "google"
	Apple  = "apple"
)

// Purchase is one a store vouches for.
type Purchase struct {
	ID      string // the order at Google, the transaction at Apple
	Account string // whom the app said it was for, see Account
}

type Store interface {
	// Check looks a purchase up by what the app got: Google's purchase token
	// or Apple's transaction ID.
	Check(ctx context.Context, product, proof string) (Purchase, error)
	// Refunded names the purchases that the store took back lately. Google
	// lists them; Apple is asked about each of ids.
	Refunded(ctx context.Context, ids []string) ([]string, error)
}

// Account is how the stores know a player: a UUID, because Apple takes nothing
// else, that does not give the player's ID away.
func Account(player string) string {
	h := sha256.Sum256([]byte("purchase:" + player))
	h[6], h[8] = h[6]&0x0f|0x80, h[8]&0x3f|0x80 // version 8, one's own scheme
	return fmt.Sprintf("%x-%x-%x-%x-%x", h[:4], h[4:6], h[6:8], h[8:10], h[10:16])
}

// Ledger is where paid purchases are written down.
type Ledger interface {
	Purchases(ctx context.Context, store string) ([]string, error)
	Refund(ctx context.Context, store, id string) error
}

// TakeBack takes the pearls of refunded purchases back, now and every few
// hours until ctx ends.
func TakeBack(ctx context.Context, stores map[string]Store, l Ledger) {
	for {
		for name, s := range stores {
			if err := takeBack(ctx, name, s, l); err != nil && ctx.Err() == nil {
				slog.Error("refunds not checked", "store", name, "err", err)
			}
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(6 * time.Hour):
		}
	}
}

func takeBack(ctx context.Context, name string, s Store, l Ledger) error {
	ids, err := l.Purchases(ctx, name)
	if err != nil || len(ids) == 0 {
		return err
	}
	// What was found before an error is still taken back.
	back, err := s.Refunded(ctx, ids)
	for _, id := range back {
		err = errors.Join(err, l.Refund(ctx, name, id))
	}
	return err
}
