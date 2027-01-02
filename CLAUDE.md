# Flap Trap

Turn-based 1v1 chicken duel. Decisions: `docs/DESIGN.md` (source of truth, Turkish).
`docs/prototype/` is a throwaway web trial, a reference for looks only.

## Commands

- `docker compose -f deploy/docker-compose.local.yml up -d --build --wait` runs the server on :8080, PostgreSQL on :5433 and a mailbox on :8028
- `cd server && go vet ./... && go test -race ./...`; set `ORDEK_TEST_DATABASE_URL` (PostgreSQL) or the `api` and `store` tests are skipped
- `godot --headless --path app --import`, then `godot --headless --path app -s tests/check.gd`, `-s tests/ads.gd`, `-s tests/till.gd`, `-s tests/tap.gd`, `-s tests/lesson.gd`, `-s tests/menu.gd` and `-s tests/speed.gd` (Godot 4.8)
- `godot --path app -s tools/bake.gd` rebuilds the models; it needs a display (`xvfb-run` will do)
- `xvfb-run godot --path app -s tools/portraits.gd` draws the small pictures of bosses and items again
- `xvfb-run godot --path app -s tools/cover.gd` draws the picture of the first screen again; `tools/bake.gd -- faces` rebuilds only the faces
- `python3 app/tools/assets.py` fetches the CC0 textures and props again; it needs numpy, pillow, bpy and polyhaven.com. Bake afterwards
- `bash app/tools/ios_plugins.sh` fetches the iPhone plugins (not in git) before an iOS export
- `python3 app/tools/sounds.py` rebuilds the sounds; it needs numpy, ffmpeg and bigsoundbank.com

## Rules

- Game rules live in `server/internal/duel`, with no I/O. `app/duel.gd` mirrors them for offline bot matches; change both.
- The server is authoritative; clients send intents only.
- Cosmetics are data (`config/cosmetics.json`) and never affect the rules. `app/cosmetics.json` is a copy; keep them equal.
- Every chicken model follows the sockets, materials and animation names in `docs/DESIGN.md`.
- Record every task in `CHANGELOG.md` under *Unreleased*, in the same commit.
