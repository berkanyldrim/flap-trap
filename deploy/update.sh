#!/usr/bin/env bash
# Brings the server up to date with the repository. Matches being played end,
# so run it at a quiet hour. Run it from anywhere on the server.
set -euo pipefail
cd "$(dirname "$0")"

git pull --ff-only
docker compose build
docker compose up -d --remove-orphans --wait
docker compose ps
