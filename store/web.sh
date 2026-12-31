#!/usr/bin/env bash
# Draws the website's pictures again, into server/internal/api/site: bash store/web.sh
# Needs godot (4.7), xvfb-run, ImageMagick and, for the fonts, pip install fonttools brotli.
set -euo pipefail
cd "$(dirname "$0")/.."
raw=$(mktemp -d); site=server/internal/api/site
trap 'rm -r "$raw"' EXIT
mkdir -p $site
runs=()
for scene in day night lotus stage sprites; do # each alone: a scene leaves its birds behind
	OUT=$raw SCENES=$scene ORDEK_FRESH=1 xvfb-run -a -s '-screen 0 2600x2900x24' godot --path app --rendering-driver opengl3 --audio-driver Dummy \
		--resolution 2400x1300 --position 0,0 -s "$PWD/store/web.gd" >"$raw/$scene.log" 2>&1 &
	runs+=($!)
done
for run in "${runs[@]}"; do wait "$run"; done
if grep 'SCRIPT ERROR' "$raw"/*.log; then exit 1; fi
for f in day day_tall night night_tall lotus lotus_tall stage stage_tall; do convert "$raw/$f.png" -quality 80 $site/$f.webp; done
for f in red blue egg bale; do convert "$raw/$f.png" -quality 84 $site/$f.webp; done
convert app/icons/logo.png -resize 560x -quality 86 $site/logo.webp
convert app/icon.png -resize 192x $site/icon.png
convert "$raw/stage.png" -resize 1375x630^ -gravity east -crop 1200x630+0+0 +repage -quality 84 $site/share.jpg
convert app/textures/wood.jpg -quality 70 $site/wood.webp
for f in foot wing hit; do cp app/icons/$f.svg $site/; done
for f in corn shield wings; do convert app/icons/item_$f.png $site/item_$f.webp; done
for f in Baloo2 Nunito; do
	pyftsubset app/fonts/$f.ttf --unicodes='U+20-7E,U+A0-FF,U+11E-11F,U+130-131,U+15E-15F,U+2013-2014,U+2018-201D,U+2026' --flavor=woff2 --layout-features='*' --output-file=$site/$f.woff2
done
# Where the corners of the tiles are on the two pictures of the board, for play.js.
echo "const CORNERS = { wide: $(cat "$raw/day.json"), tall: $(cat "$raw/day_tall.json") }" >$site/corners.js
