-- +goose Up
-- The key of the operator's authenticator app, one at most. Deleting it lets
-- the next sign-in with the password set up a new one.
CREATE TABLE admin_key (
    one boolean PRIMARY KEY DEFAULT true CHECK (one),
    key bytea NOT NULL
);

-- +goose Down
DROP TABLE admin_key;
