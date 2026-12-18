#!/bin/bash
# Writes the Plex-gold twins of the sidebar's selected icons (needs ImageMagick
# 7): nav_*_selected.png and lib_*_selected.png -> *_selected_plex.png.
#
# The purple originals are single-colour glyphs (#BD3EED, all shape in alpha),
# so the twin is the same alpha over solid gold. The originals are not touched.
set -euo pipefail
cd "$(dirname "$0")/../images"
GOLD="#E5A00D"

for f in nav_*_selected.png lib_*_selected.png; do
    case "$f" in *_plex.png) continue ;; esac
    magick "$f" \( +clone -alpha extract \) \( -clone 0 -alpha off -fill "$GOLD" -colorize 100 \) \
        -delete 0 +swap -compose CopyOpacity -composite \
        -define png:color-type=6 -strip "${f%.png}_plex.png"
done
