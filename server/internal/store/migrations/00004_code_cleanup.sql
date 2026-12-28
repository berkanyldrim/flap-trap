-- +goose Up
CREATE INDEX email_codes_first_sent ON email_codes (first_sent); -- old ones are deleted whenever a code is asked for

-- +goose Down
DROP INDEX email_codes_first_sent;
