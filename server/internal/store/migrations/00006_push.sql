-- +goose Up
-- Where notices for the phone that holds this session go. They end with the session.
ALTER TABLE sessions
    ADD push_platform text,
    ADD push_token    text UNIQUE;

-- +goose Down
ALTER TABLE sessions DROP push_platform, DROP push_token;
