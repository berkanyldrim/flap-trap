-- +goose Up
-- Matches between two people, to count how often the same two meet in a day.
CREATE TABLE matches (
    id        text PRIMARY KEY, -- so that no match counts twice
    winner_id text NOT NULL REFERENCES players ON DELETE CASCADE,
    loser_id  text NOT NULL REFERENCES players ON DELETE CASCADE,
    ended_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX matches_winner ON matches (winner_id, ended_at);
CREATE INDEX matches_loser ON matches (loser_id, ended_at);

-- +goose Down
DROP TABLE matches;
