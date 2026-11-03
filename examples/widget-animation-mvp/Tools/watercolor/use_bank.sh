#!/bin/bash
# Chooses the loop the MVP's "Running Person" widget plays, by copying a bank's 30 picture fonts (the MVP's own font names,
# Longroad2DRun0..29) and its Reduce Motion poster over Resources/. No Swift or project.yml change: regenerate, build, install.
#
#   Tools/watercolor/use_bank.sh watercolor-walk-510-q88   # the watercolor walk, 510 px (170 pt at 3x), 29.8 MiB decoded
#   Tools/watercolor/use_bank.sh watercolor-walk-255-q88   # the same at 255 px, 7.4 MiB decoded
#   Tools/watercolor/use_bank.sh legacy                    # back to the checked-in cartoon runner (git checkout)
#
# The "Figure Overlay (test)" widget does not depend on this choice: its fonts (LRFigure0..29) are always installed.
set -euo pipefail
MVP=$(cd "$(dirname "$0")/../.." && pwd)
case "${1:-}" in
    legacy)
        git -C "$MVP" checkout -- Resources/Fonts Resources/Assets.xcassets/RunnerPoster.imageset
        ;;
    "")
        echo "usage: use_bank.sh <bank under Banks/> | legacy" >&2
        exit 2
        ;;
    *)
        BANK="$MVP/Banks/$1"
        if [ ! -f "$BANK/bank.json" ] || [ "$(ls "$BANK"/Fonts/Longroad2DRun*-Regular.ttf | wc -l)" -ne 30 ]; then
            echo "use_bank.sh: $BANK is not a 30-font bank" >&2
            exit 2
        fi
        cp "$BANK"/Fonts/Longroad2DRun*-Regular.ttf "$MVP/Resources/Fonts/"
        cp "$BANK/poster.png" "$MVP/Resources/Assets.xcassets/RunnerPoster.imageset/RunnerPoster.png"
        ;;
esac
echo "Running Person now plays: $1. Next: cd $MVP && xcodegen generate, then build and install from Xcode."
