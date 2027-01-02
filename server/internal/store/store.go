// Package store keeps the players in PostgreSQL.
package store

import (
	"context"
	"embed"
	"errors"
	"fmt"
	"io/fs"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/jackc/pgx/v5/stdlib"
	"github.com/pressly/goose/v3"

	"github.com/berkanyldrim/flap-trap/server/internal/cosmetics"
	"github.com/berkanyldrim/flap-trap/server/internal/league"
	"github.com/berkanyldrim/flap-trap/server/internal/match"
)

var ErrNoPlayer = errors.New("store: no such player")

//go:embed migrations/*.sql
var migrations embed.FS

const meetings = 5 // matches a day that count between the same two players

type Store struct {
	db     *pgxpool.Pool
	ladder ladder
	Earn   cosmetics.Earn // what matches pay
	Fresh  time.Duration  // how old the others' scores may be in a player's place
}

type Player struct {
	ID       string
	Username string // the chicken's name
	Name     string // the profile's
	Loadout  cosmetics.Loadout
	Owned    []cosmetics.Ref // beyond the starter items
	league.Standing
	Played int
	Won    int
	Place  int // among everybody, from 1; equals share it
	Crumbs int
	Pearls int
	Videos int // ads that paid in the last 24 hours
	Muted  bool
	Avoid  []string // ids of the players they blocked, and who blocked them
}

// Open connects and brings the schema up to date.
func Open(ctx context.Context, url string) (*Store, error) {
	db, err := pgxpool.New(ctx, url)
	if err != nil {
		return nil, fmt.Errorf("store: %w", err)
	}
	if err := migrate(ctx, db); err != nil {
		db.Close()
		return nil, fmt.Errorf("store: migrations: %w", err)
	}
	return &Store{db: db, Fresh: 10 * time.Second}, nil
}

func (s *Store) Close() { s.db.Close() }

func migrate(ctx context.Context, db *pgxpool.Pool) error {
	conn := stdlib.OpenDBFromPool(db)
	defer conn.Close()
	dir, err := fs.Sub(migrations, "migrations")
	if err != nil {
		return err
	}
	p, err := goose.NewProvider(goose.DialectPostgres, conn, dir)
	if err != nil {
		return err
	}
	_, err = p.Up(ctx)
	return err
}

func (s *Store) Player(ctx context.Context, id string) (Player, error) {
	p := Player{ID: id}
	err := s.db.QueryRow(ctx, `
		SELECT username, name, loadout, league, points, played, won, crumbs, pearls, muted,
		       ARRAY(SELECT blocked_id FROM blocks WHERE player_id = p.id UNION SELECT player_id FROM blocks WHERE blocked_id = p.id),
		       (SELECT coalesce(jsonb_agg(jsonb_build_object('slot', slot, 'id', item_id) ORDER BY acquired_at), '[]')
		        FROM player_items WHERE player_id = p.id),
		       (SELECT count(*) FROM wallet_entries WHERE player_id = p.id AND created_at > now() - interval '1 day' AND reason = 'ad')
		FROM players p WHERE id = $1`, id).
		Scan(&p.Username, &p.Name, &p.Loadout, &p.League, &p.Points, &p.Played, &p.Won, &p.Crumbs, &p.Pearls, &p.Muted, &p.Avoid, &p.Owned, &p.Videos)
	if errors.Is(err, pgx.ErrNoRows) {
		return p, ErrNoPlayer
	}
	if err == nil {
		p.Place, err = s.place(ctx, p)
	}
	return p, err
}

// Top lists the best n players who have played, best first.
func (s *Store) Top(ctx context.Context, n int) ([]Player, error) {
	rows, _ := s.db.Query(ctx, `
		SELECT id, username, name, loadout, league, points, played, won, rank() OVER (ORDER BY league DESC, points DESC, won DESC)
		FROM players WHERE played > 0 AND NOT banned
		ORDER BY league DESC, points DESC, won DESC, created_at LIMIT $1`, n)
	return pgx.CollectRows(rows, func(row pgx.CollectableRow) (p Player, err error) {
		err = row.Scan(&p.ID, &p.Username, &p.Name, &p.Loadout, &p.League, &p.Points, &p.Played, &p.Won, &p.Place)
		return p, err
	})
}

// Played is a finished match as one of its players sees it.
type Played struct {
	Mode  match.Mode `json:"mode"`
	Won   bool       `json:"won"`
	Rival string     `json:"rival"` // username, empty for a bot
	At    int64      `json:"at"`    // Unix seconds
}

// History lists a player's last n matches, the newest first.
func (s *Store) History(ctx context.Context, id string, n int) ([]Played, error) {
	rows, _ := s.db.Query(ctx, `
		SELECT m.mode, m.winner_id IS NOT DISTINCT FROM $1, coalesce(p.username, ''), extract(epoch FROM m.ended_at)::bigint
		FROM matches m LEFT JOIN players p ON p.id = CASE WHEN m.winner_id = $1 THEN m.loser_id ELSE m.winner_id END
		WHERE m.winner_id = $1 OR m.loser_id = $1 ORDER BY m.ended_at DESC LIMIT $2`, id, n)
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Played])
}

func (s *Store) Edit(ctx context.Context, id, name string, look cosmetics.Loadout) error {
	_, err := s.db.Exec(ctx, `UPDATE players SET name = $2, loadout = $3 WHERE id = $1`, id, name, look)
	return err
}

// Record saves a finished match and pays for it; it is the hub's match.Record.
// A ranked match moves both on the ladder. One against a bot only pays. The same
// match again is an error, and changes nothing.
func (s *Store) Record(m match.Ended) (out [2]match.Outcome, err error) {
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	people := m.Winner != "" && m.Loser != ""
	var unpaid match.Unpaid
	err = pgx.BeginFunc(ctx, s.db, func(tx pgx.Tx) error {
		// One order for everybody, so that two matches ending at once cannot deadlock.
		if _, err := tx.Exec(ctx, `SELECT 1 FROM players WHERE id IN ($1, $2) ORDER BY id FOR UPDATE`, m.Winner, m.Loser); err != nil {
			return err
		}
		if people {
			var met int
			if err := tx.QueryRow(ctx, `
				SELECT count(*) FROM matches WHERE ended_at > now() - interval '1 day'
				AND (winner_id = $1 AND loser_id = $2 OR winner_id = $2 AND loser_id = $1)`, m.Winner, m.Loser).Scan(&met); err != nil {
				return err
			}
			switch {
			case met >= meetings:
				unpaid = match.Again
			case m.Short:
				unpaid = match.Short
			}
		}
		if _, err := tx.Exec(ctx, `INSERT INTO matches (id, winner_id, loser_id, mode) VALUES ($1, nullif($2, ''), nullif($3, ''), $4)`, m.ID, m.Winner, m.Loser, m.Mode); err != nil {
			return err
		}
		for i, id := range [2]string{m.Winner, m.Loser} {
			if id == "" { // a bot
				continue
			}
			won, pays := i == 0, s.Earn.Win
			if !won {
				pays = s.Earn.Loss
			}
			counts := unpaid == "" || unpaid == match.Short && !won // whoever gives up still loses
			out[i].Unpaid = unpaid
			if people {
				var st league.Standing
				if err := tx.QueryRow(ctx, `SELECT league, points FROM players WHERE id = $1`, id).Scan(&st.League, &st.Points); err != nil {
					return err
				}
				if m.Mode == match.Ranked && counts {
					st = st.After(won)
				}
				out[i].Rank = st.Rank()
				if counts {
					if _, err := tx.Exec(ctx, `
						UPDATE players SET league = $2, points = $3, played = played + 1, won = won + $4::bool::int
						WHERE id = $1`, id, st.League, st.Points, won); err != nil {
						return err
					}
				}
			}
			if !counts || !won && m.Forfeit {
				continue
			}
			var err error
			if out[i].Earned, err = s.earn(ctx, tx, id, m.ID, pays); err != nil {
				return err
			}
		}
		return nil
	})
	return out, err
}
