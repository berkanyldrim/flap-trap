package store

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

/* ---- what the admin panel reads and does ---- */

// Counts are the numbers of the panel's first page.
type Counts struct {
	Players, New int // new in the last 24 hours
	Week         int // players seen in the last 7 days
	Matches      int // between people, in the last 24 hours
}

func (s *Store) Counts(ctx context.Context) (c Counts, err error) {
	err = s.db.QueryRow(ctx, `
		SELECT (SELECT count(*) FROM players),
		       (SELECT count(*) FROM players WHERE created_at > now() - interval '1 day'),
		       (SELECT count(DISTINCT player_id) FROM sessions WHERE used_at > now() - interval '7 days'),
		       (SELECT count(*) FROM matches WHERE ended_at > now() - interval '1 day' AND winner_id IS NOT NULL AND loser_id IS NOT NULL)`).
		Scan(&c.Players, &c.New, &c.Week, &c.Matches)
	return c, err
}

// Report is a chat that a player reported.
type Report struct {
	ID         int64
	ReporterID string
	Reporter   string
	ReportedID string
	Reported   string
	Muted      bool // the reported player may not chat already
	Talk       []Said
	At         time.Time
	Closed     *time.Time
}

const reports = `
	SELECT r.id, r.reporter_id, a.username, r.reported_id, b.username, b.muted, r.talk, r.created_at, r.closed_at
	FROM reports r JOIN players a ON a.id = r.reporter_id JOIN players b ON b.id = r.reported_id `

// OpenReports lists those that wait to be judged, the oldest first.
func (s *Store) OpenReports(ctx context.Context) ([]Report, error) {
	rows, _ := s.db.Query(ctx, reports+`WHERE r.closed_at IS NULL ORDER BY r.id LIMIT 50`)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Report])
}

// ReportsAbout lists what was reported about a player, the newest first.
func (s *Store) ReportsAbout(ctx context.Context, id string) ([]Report, error) {
	rows, _ := s.db.Query(ctx, reports+`WHERE r.reported_id = $1 ORDER BY r.id DESC LIMIT 50`, id)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Report])
}

// CloseReport marks a report as judged, and mutes the reported player if asked to.
func (s *Store) CloseReport(ctx context.Context, report int64, mute bool) error {
	_, err := s.db.Exec(ctx, `
		WITH r AS (UPDATE reports SET closed_at = coalesce(closed_at, now()) WHERE id = $1 RETURNING reported_id)
		UPDATE players SET muted = true WHERE $2 AND id = (SELECT reported_id FROM r)`, report, mute)
	return err
}

// Found is a player as the panel lists them.
type Found struct {
	ID, Username, Name, Email string
	Muted, Banned             bool
	Joined                    time.Time
	Seen                      *time.Time // to the day; none without a session
}

const found = `
	SELECT id, username, name, coalesce(email, ''), muted, banned, created_at,
	       (SELECT max(used_at) FROM sessions WHERE player_id = players.id)
	FROM players `

// Find lists players whose names or address contain text, the newest first.
func (s *Store) Find(ctx context.Context, text string) ([]Found, error) {
	rows, _ := s.db.Query(ctx, found+`
		WHERE strpos(username_key, $1) > 0 OR strpos(lower(name), lower($2)) > 0 OR strpos(lower(email), lower($2)) > 0
		ORDER BY created_at DESC LIMIT 50`, strings.ToLower(unmark.Replace(text)), text)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Found])
}

func (s *Store) Found(ctx context.Context, id string) (Found, error) {
	rows, _ := s.db.Query(ctx, found+`WHERE id = $1`, id)
	f, err := pgx.CollectExactlyOneRow(rows, pgx.RowToStructByPos[Found])
	if errors.Is(err, pgx.ErrNoRows) {
		err = ErrNoPlayer
	}
	return f, err
}

// Mute takes the chat from a player, from their next match on, or gives it back.
func (s *Store) Mute(ctx context.Context, id string, muted bool) error {
	_, err := s.db.Exec(ctx, `UPDATE players SET muted = $2 WHERE id = $1`, id, muted)
	return err
}

// Ban signs a player out everywhere and keeps them out, or lets them in again.
func (s *Store) Ban(ctx context.Context, id string, banned bool) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `UPDATE players SET banned = $2 WHERE id = $1`, id, banned)
		if err == nil && banned {
			_, err = tx.Exec(ctx, `DELETE FROM sessions WHERE player_id = $1`, id)
		}
		return err
	})
}

// Gift gives a player money, or takes it with an amount below zero, but never
// more than they have. The same form sent twice counts once.
func (s *Store) Gift(ctx context.Context, id, currency string, amount int, form string) error {
	return pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `SELECT id FROM players WHERE id = $1 FOR UPDATE`, id).Scan(&id); errors.Is(err, pgx.ErrNoRows) {
			return ErrNoPlayer
		} else if err != nil {
			return err
		}
		var done bool
		if err := tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM wallet_entries WHERE player_id = $1 AND reason = 'gift' AND source = $2)`, id, form).Scan(&done); err != nil || done {
			return err
		}
		return pay(ctx, tx, id, currency, amount, "gift", form)
	})
}

// Entry is one change of a balance.
type Entry struct {
	PlayerID, Username string
	Currency           string
	Amount             int
	Reason, Source     string
	At                 time.Time
}

const entries = `
	SELECT w.player_id, p.username, w.currency, w.amount, w.reason, w.source, w.created_at
	FROM wallet_entries w JOIN players p ON p.id = w.player_id `

// Entries lists the latest changes of a player's balances.
func (s *Store) Entries(ctx context.Context, id string) ([]Entry, error) {
	rows, _ := s.db.Query(ctx, entries+`WHERE w.player_id = $1 ORDER BY w.created_at DESC, w.id DESC LIMIT 30`, id)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Entry])
}

// Till lists the latest purchases, refunds and gifts of all players.
func (s *Store) Till(ctx context.Context) ([]Entry, error) {
	rows, _ := s.db.Query(ctx, entries+`WHERE w.reason IN ('purchase', 'refund', 'gift') ORDER BY w.id DESC LIMIT 100`)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Entry])
}

// Sold sums up the purchases of the last 30 days that were not refunded, by
// the pearls of the pack.
func (s *Store) Sold(ctx context.Context) (map[int]int, error) {
	rows, err := s.db.Query(ctx, `
		SELECT amount, count(*) FROM wallet_entries w
		WHERE reason = 'purchase' AND created_at > now() - interval '30 days'
		AND NOT EXISTS (SELECT 1 FROM wallet_entries r WHERE r.reason = 'refund' AND r.source = w.source)
		GROUP BY amount`)
	if err != nil {
		return nil, err
	}
	sold := map[int]int{}
	var pearls, count int
	_, err = pgx.ForEachRow(rows, []any{&pearls, &count}, func() error { sold[pearls] = count; return nil })
	return sold, err
}

// AdminKey is the key of the operator's authenticator app, nil until one is set up.
func (s *Store) AdminKey(ctx context.Context) (key []byte, err error) {
	err = s.db.QueryRow(ctx, `SELECT key FROM admin_key`).Scan(&key)
	if errors.Is(err, pgx.ErrNoRows) {
		err = nil
	}
	return key, err
}

// SetAdminKey keeps the first key it is given, and reports whether this was it.
func (s *Store) SetAdminKey(ctx context.Context, key []byte) (bool, error) {
	tag, err := s.db.Exec(ctx, `INSERT INTO admin_key (key) VALUES ($1) ON CONFLICT DO NOTHING`, key)
	return tag.RowsAffected() == 1, err
}
