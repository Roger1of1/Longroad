#!/bin/bash
# Chooses what the MVP's two test widgets play, from a bank under Banks/ (no change to project.yml; regenerate, build, install):
#
#   Tools/watercolor/use_bank.sh watercolor-walk-510-q88   # Running Person: the watercolor walk, 510 px (170 pt at 3x)
#   Tools/watercolor/use_bank.sh stack-walk-s05-b0-340     # Running Person: a widget-bake stack bank (plan B)
#   Tools/watercolor/use_bank.sh tile-walk-s18-b4c-3x      # Figure Overlay (test): a widget-bake tile bank (plan A)
#   Tools/watercolor/use_bank.sh legacy                    # both back to the checked-in state (git checkout)
#
# A stack bank (bank.json "scheme": "stack", or no scheme: the 2 November banks) replaces Running Person's 30 picture fonts
# (Longroad2DRun0..29) and its Reduce Motion poster. A tile bank ("scheme": "exclusive-tile", from tools/widget-bake/bake.sh
# --install) replaces Figure Overlay's 30 transparent fonts (LRFigure0..29), its backdrop (OverlayBackdrop: the systemSmall picture
# at the bank's slope) and the tile's place (Shared/FigureOverlayTile+Bank.swift, and Tools/watercolor/overlay-tile.json for
# analyze_recording.py --overlay). The other widget keeps what it had.
set -euo pipefail
MVP=$(cd "$(dirname "$0")/../.." && pwd)
case "${1:-}" in
    legacy)
        git -C "$MVP" checkout -- Resources/Fonts Resources/Assets.xcassets/RunnerPoster.imageset \
            Resources/Assets.xcassets/OverlayBackdrop.imageset Shared/FigureOverlayTile+Bank.swift Tools/watercolor/overlay-tile.json
        echo "Both widgets now play the checked-in banks. Next: cd $MVP && xcodegen generate, then build and install from Xcode."
        exit 0
        ;;
    "")
        echo "usage: use_bank.sh <bank under Banks/> | legacy" >&2
        exit 2
        ;;
esac
BANK="$MVP/Banks/$1"
if [ ! -f "$BANK/bank.json" ]; then
    echo "use_bank.sh: $BANK has no bank.json" >&2
    exit 2
fi
SCHEME=$(sed -n 's/.*"scheme": *"\([a-z-]*\)".*/\1/p' "$BANK/bank.json" | head -1)
case "${SCHEME:-stack}" in
    stack)
        if [ "$(ls "$BANK"/Fonts/Longroad2DRun*-Regular.ttf 2> /dev/null | wc -l)" -ne 30 ]; then
            echo "use_bank.sh: $BANK is not a 30-font stack bank" >&2
            exit 2
        fi
        cp "$BANK"/Fonts/Longroad2DRun*-Regular.ttf "$MVP/Resources/Fonts/"
        cp "$BANK/poster.png" "$MVP/Resources/Assets.xcassets/RunnerPoster.imageset/RunnerPoster.png"
        echo "Running Person now plays: $1."
        ;;
    exclusive-tile)
        if [ "$(ls "$BANK"/Fonts/LRFigure*-Regular.ttf 2> /dev/null | wc -l)" -ne 30 ] || [ ! -f "$BANK/OverlayBackdrop.jpg" ]; then
            echo "use_bank.sh: $BANK is not a 30-font tile bank with its backdrop" >&2
            exit 2
        fi
        cp "$BANK"/Fonts/LRFigure*-Regular.ttf "$MVP/Resources/Fonts/"
        cp "$BANK/OverlayBackdrop.jpg" "$MVP/Resources/Assets.xcassets/OverlayBackdrop.imageset/OverlayBackdrop.jpg"
        # The tile's place, from bank.json's "tile": {"x", "y", "edge", "px3x": [x, y, edge], "sweptBoxPx3x": [...]}.
        TILE=$(tr -d '\n ' < "$BANK/bank.json" | sed -n 's/.*"tile":{\([^}]*\)}.*/\1/p')
        field() { echo "$TILE" | sed -n "s/.*\"$1\":\([-0-9.eE]*\).*/\1/p"; }
        array() { echo "$TILE" | sed -n "s/.*\"$1\":\[\([-0-9.,]*\)\].*/\1/p"; }
        X=$(field x); Y=$(field y); EDGE=$(field edge); PX=$(array px3x); SWEPT=$(array sweptBoxPx3x)
        if [ -z "$X" ] || [ -z "$Y" ] || [ -z "$EDGE" ] || [ -z "$PX" ]; then
            echo "use_bank.sh: $BANK/bank.json has no tile" >&2
            exit 2
        fi
        cat > "$MVP/Shared/FigureOverlayTile+Bank.swift" <<SWIFT
import CoreGraphics

// The tile bank the Figure Overlay (test) widget plays: written by Tools/watercolor/use_bank.sh from the bank's bank.json
// (\`use_bank.sh legacy\` restores this file). Fractions of the widget's side.
extension FigureOverlayTile {
    static let bank = "$1"
    static let x: CGFloat = $X
    static let y: CGFloat = $Y
    static let edge: CGFloat = $EDGE
}
SWIFT
        IFS=, read -r PX0 PX1 PX2 <<< "$PX"
        printf '{\n  "bank": "%s",\n  "x": %s,\n  "y": %s,\n  "edge": %s,\n  "px3x": [%s, %s, %s],\n  "sweptBoxPx3x": [%s]\n}\n' \
            "$1" "$X" "$Y" "$EDGE" "$PX0" "$PX1" "$PX2" "$(echo "$SWEPT" | sed 's/,/, /g')" > "$MVP/Tools/watercolor/overlay-tile.json"
        echo "Figure Overlay (test) now plays: $1."
        ;;
    *)
        echo "use_bank.sh: $BANK: unknown scheme $SCHEME" >&2
        exit 2
        ;;
esac
echo "Next: cd $MVP && xcodegen generate, then build and install from Xcode."
