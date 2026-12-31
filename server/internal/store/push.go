package store

import (
	"context"

	"github.com/jackc/pgx/v5"

	"github.com/berkanyldrim/noobducky/server/internal/auth"
)

// Phone is where notices for a player go.
type Phone struct {
	Platform string // "android" or "ios"
	Token    string // the phone's address at Google or Apple
}

// SetPhone ties a phone to the session it signed in with. The phone leaves the
// session it had before, so that nobody gets the notices of whoever used it last.
func (s *Store) SetPhone(ctx context.Context, session string, p Phone) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		if err := forget(ctx, tx, p); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `UPDATE sessions SET push_platform = $2, push_token = $3 WHERE token_hash = $1`, auth.HashToken(session), p.Platform, p.Token)
		return err
	})
}

// Phones lists where a player is signed in and takes notices.
func (s *Store) Phones(ctx context.Context, player string) ([]Phone, error) {
	rows, _ := s.db.Query(ctx, `
		SELECT push_platform, push_token FROM sessions
		WHERE player_id = $1 AND push_token IS NOT NULL AND used_at > now() - $2::interval`, player, sessionLife)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Phone])
}

// ForgetPhone drops a phone that no longer has the game.
func (s *Store) ForgetPhone(ctx context.Context, p Phone) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error { return forget(ctx, tx, p) })
}

func forget(ctx context.Context, tx pgx.Tx, p Phone) error {
	_, err := tx.Exec(ctx, `UPDATE sessions SET push_platform = NULL, push_token = NULL WHERE push_token = $1`, p.Token)
	return err
}
