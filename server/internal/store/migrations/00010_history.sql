-- +goose Up
-- The history that players see: how they met, and matches against a server bot too.
ALTER TABLE matches ADD COLUMN mode text NOT NULL DEFAULT ''; -- '' before this
ALTER TABLE matches ALTER COLUMN winner_id DROP NOT NULL; -- none for a bot
ALTER TABLE matches ALTER COLUMN loser_id DROP NOT NULL;

-- +goose Down
DELETE FROM matches WHERE winner_id IS NULL OR loser_id IS NULL;
ALTER TABLE matches ALTER COLUMN loser_id SET NOT NULL;
ALTER TABLE matches ALTER COLUMN winner_id SET NOT NULL;
ALTER TABLE matches DROP COLUMN mode;
