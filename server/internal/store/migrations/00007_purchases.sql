-- +goose Up
-- A refund may take back pearls that were spent: the player then owes them.
ALTER TABLE players DROP CONSTRAINT players_pearls_check;
-- Reasons since: ad, purchase, refund. The source of the last two is the store
-- and its number for the purchase, which pays one player, once.
CREATE UNIQUE INDEX wallet_entries_purchases ON wallet_entries (reason, source) WHERE reason IN ('purchase', 'refund');

-- +goose Down
DROP INDEX wallet_entries_purchases;
UPDATE players SET pearls = 0 WHERE pearls < 0;
ALTER TABLE players ADD CONSTRAINT players_pearls_check CHECK (pearls >= 0);
