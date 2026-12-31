-- +goose Up
ALTER TABLE players ADD COLUMN banned boolean NOT NULL DEFAULT false; -- may not sign in, set in the admin panel
ALTER TABLE reports ADD COLUMN closed_at timestamptz; -- the operator has judged it

-- +goose Down
ALTER TABLE reports DROP COLUMN closed_at;
ALTER TABLE players DROP COLUMN banned;
