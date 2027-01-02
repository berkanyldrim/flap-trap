#!/usr/bin/env bash
# Draws the website's pictures again, into server/internal/api/site: bash store/web.sh
# Needs godot (4.8), xvfb-run, ImageMagick and, for the fonts, pip install fonttools brotli.
set -euo pipefail
cd "$(dirname "$0")/.."
raw=$(mktemp -d); site=server/internal/api/site
trap 'rm -r "$raw"' EXIT
mkdir -p $site
runs=()
godot --headless --path app --import >/dev/null 2>&1
for scene in hero board night lotus cast; do # each alone: a scene leaves its birds behind
	OUT=$raw SCENES=$scene ORDEK_FRESH=1 xvfb-run -a -s '-screen 0 3300x2900x24' godot --path app --rendering-driver opengl3 --audio-driver Dummy \
		--resolution 2400x1300 --position 0,0 -s "$PWD/store/web.gd" >"$raw/$scene.log" 2>&1 &
	runs+=($!)
done
for run in "${runs[@]}"; do wait "$run"; done
if grep 'SCRIPT ERROR' "$raw"/*.log; then exit 1; fi
for f in hero hero_tall night lotus; do convert "$raw/$f.png" -quality 82 $site/$f.webp; done
convert "$raw/board.png" -resize 1500x -quality 86 $site/board.webp
for f in mole bull frog crow bird{0..6} winner loser; do convert "$raw/$f.png" -resize 'x640>' -quality 86 $site/$f.webp; done
cp app/icons/{foot,wing,egg}.svg $site/
convert app/icons/logo.png -resize 560x -quality 86 $site/logo.webp
convert app/icons/logo.png -resize 480x -strip PNG32:$site/logo.png # for the e-mails, not every mail app knows webp
convert app/icon.png -resize 192x $site/icon.png
convert "$raw/hero.png" -gravity center -crop 2438x1280+250+0 +repage -resize 1200x630! -quality 84 $site/share.jpg
for f in Baloo2 Nunito; do
	pyftsubset app/fonts/$f.ttf --unicodes='U+20-7E,U+A0-FF,U+11E-11F,U+130-131,U+15E-15F,U+2013-2014,U+2018-201D,U+2026' --flavor=woff2 --layout-features='*' --output-file=$site/$f.woff2
done
