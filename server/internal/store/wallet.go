package store

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"

	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
)

var (
	ErrPoor     = errors.New("store: not enough money")
	ErrNotYours = errors.New("store: another player's purchase")
)

// pay changes a balance and writes it down. The caller holds the player's row.
// Only a refund may leave a debt, and what comes in then pays it off.
func pay(ctx context.Context, tx pgx.Tx, id, currency string, amount int, reason, source string) error {
	tag, err := tx.Exec(ctx, `
		UPDATE players SET crumbs = crumbs + CASE $2::text WHEN 'crumbs' THEN $3::int ELSE 0 END,
		                   pearls = pearls + CASE $2::text WHEN 'pearls' THEN $3::int ELSE 0 END
		WHERE id = $1 AND CASE $2::text WHEN 'crumbs' THEN crumbs ELSE pearls END + $3::int >= 0
		      OR id = $1 AND ($3::int > 0 OR $4 = 'refund')`, id, currency, amount, reason)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return ErrPoor
	}
	_, err = tx.Exec(ctx, `INSERT INTO wallet_entries (player_id, currency, amount, reason, source) VALUES ($1, $2, $3, $4, $5)`,
		id, currency, amount, reason, source)
	return err
}

// earn pays a player for a match, up to the most a day may bring. It returns
// what was paid.
func (s *Store) earn(ctx context.Context, tx pgx.Tx, id, game string, amount int) (int, error) {
	var today int
	if err := tx.QueryRow(ctx, `
		SELECT coalesce(sum(amount), 0) FROM wallet_entries
		WHERE player_id = $1 AND created_at > now() - interval '1 day' AND reason = 'match'`, id).Scan(&today); err != nil {
		return 0, err
	}
	amount = min(amount, s.Earn.Day-today)
	if amount <= 0 {
		return 0, nil
	}
	return amount, pay(ctx, tx, id, cosmetics.Crumbs, amount, "match", game)
}

// Buy sells an item. Buying one again changes nothing and costs nothing, so a
// phone that missed the answer can ask again.
func (s *Store) Buy(ctx context.Context, id string, it cosmetics.Item) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT 1 FROM players WHERE id = $1 FOR UPDATE`, id); err != nil {
			return err
		}
		tag, err := tx.Exec(ctx, `INSERT INTO player_items (player_id, slot, item_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING`, id, it.Slot, it.ID)
		if err != nil || tag.RowsAffected() == 0 {
			return err
		}
		return pay(ctx, tx, id, it.Currency, -it.Price, "buy", it.Slot+"/"+it.ID)
	})
}

// RewardVideo pays for a watched ad, up to a number a day, and reports whether
// it did. Google may tell of one video (source) more than once.
func (s *Store) RewardVideo(ctx context.Context, id, source string, a cosmetics.Ads) (paid bool, err error) {
	err = pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `SELECT 1 FROM players WHERE id = $1 FOR UPDATE`, id)
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return ErrNoPlayer
		}
		var today int
		var known bool
		if err := tx.QueryRow(ctx, `
			SELECT count(*) FILTER (WHERE created_at > now() - interval '1 day'), coalesce(bool_or(source = $2), false)
			FROM wallet_entries WHERE player_id = $1 AND reason = 'ad'`, id, source).Scan(&today, &known); err != nil {
			return err
		}
		if known || today >= a.Day {
			return nil
		}
		paid = true
		return pay(ctx, tx, id, cosmetics.Crumbs, a.Reward, "ad", source)
	})
	return paid && err == nil, err
}

// Credit pays for a purchase that its store has confirmed. Told of it again,
// it changes nothing.
func (s *Store) Credit(ctx context.Context, id, shop, purchase string, pearls int) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, `SELECT 1 FROM players WHERE id = $1 FOR UPDATE`, id); err != nil {
			return err
		}
		var payer string
		err := tx.QueryRow(ctx, `SELECT player_id FROM wallet_entries WHERE reason = 'purchase' AND source = $1`, shop+":"+purchase).Scan(&payer)
		switch {
		case errors.Is(err, pgx.ErrNoRows):
			return pay(ctx, tx, id, cosmetics.Pearls, pearls, "purchase", shop+":"+purchase)
		case err == nil && payer != id:
			return ErrNotYours
		}
		return err
	})
}

// Purchases names those from a store that can still be refunded: 90 days at
// Apple, and some more to hear of it.
func (s *Store) Purchases(ctx context.Context, shop string) ([]string, error) {
	rows, _ := s.db.Query(ctx, `
		SELECT substr(source, length($1) + 2) FROM wallet_entries w
		WHERE reason = 'purchase' AND starts_with(source, $1 || ':') AND created_at > now() - interval '95 days'
		AND NOT EXISTS (SELECT 1 FROM wallet_entries r WHERE r.reason = 'refund' AND r.source = w.source)`, shop)
	return pgx.CollectRows(rows, pgx.RowTo[string])
}

// Refund takes the pearls of a purchase back, once. One that never paid here
// is no error.
func (s *Store) Refund(ctx context.Context, shop, purchase string) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		var id string
		var pearls int
		var done bool
		err := tx.QueryRow(ctx, `
			SELECT p.id FROM players p JOIN wallet_entries w ON w.player_id = p.id
			WHERE w.reason = 'purchase' AND w.source = $1 FOR UPDATE OF p`, shop+":"+purchase).Scan(&id)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil
		}
		if err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `
			SELECT sum(amount) FILTER (WHERE reason = 'purchase'), bool_or(reason = 'refund')
			FROM wallet_entries WHERE source = $1 AND reason IN ('purchase', 'refund')`, shop+":"+purchase).Scan(&pearls, &done); err != nil || done {
			return err
		}
		return pay(ctx, tx, id, cosmetics.Pearls, -pearls, "refund", shop+":"+purchase)
	})
}
