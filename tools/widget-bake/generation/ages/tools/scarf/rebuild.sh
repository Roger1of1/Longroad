#!/bin/sh
# Rebuild the scarf fix from the read-only frames: tracks, zones, fixed frames, review pictures and checks.
# Run from anywhere; writes into scarf-work/. Python: the cv-venv (numpy 2.4.6, Pillow 13.0.0, OpenCV); the review
# tools (torsotrack.py, loopdiff.py, holes.py) run with the widget-bake venv as they were written for.
set -e
S=/tmp/claude-0/-home-user-Longroad/d038225c-1dcc-56a5-bc81-a8ffa88bc36d/scratchpad
W=$S/scarf-work
R=$S/uiplan/main-ro
T=$S/pages/review-tools
CV=$S/cv-venv/bin/python
BAKE=/tmp/longroad-widget-bake-venv/bin/python
cd "$W"
STATIC="seated knees stand middle-seat middle-stand2"
YAWNS="seatedYawn standYawn"
ALL="seated seatedYawn stand standYawn knees middle-seat middle-stand2"
src() { case "$1" in middle-*) echo "$R/tools/widget-bake/drawn-ages/$1";; *) echo "$R/tools/widget-bake/drawn-frames/$1";; esac; }

# 1. measure: the scarf's paint per frame (for the fit only), the torso track, the lobe's shift (yawns)
for n in $ALL; do $CV tools/masks.py $n; done
for n in $ALL; do
  if [ "$n" = stand ]; then $CV tools/finetrack.py $n > track/$n.log; else $CV tools/finetrack.py $n --palindrome > track/$n.log; fi &
done; wait
for n in $YAWNS; do $CV tools/lobetrack.py $n --palindrome > track/$n-lobe.log & done; wait

# 2. fix
for n in $ALL; do $CV tools/fix.py $n --out "$W" > zones/$n.log 2>&1 & done; wait

# 3. review pictures and checks
mkdir -p review checks
for n in $ALL; do $CV tools/review.py $n "$W" review & done; wait
for n in $ALL; do $CV tools/checks.py $n "$W" > checks/$n.txt; done
for n in $ALL; do
  box=$($CV -c "import json; b=json.load(open('zones/$n.json'))['zoneBoxAboutOrigin']; print(','.join(str(v) for v in (b[0] - 30, b[1] + 30, b[2] - 30, b[3] + 30)))")
  $CV tools/zoneview.py zones $n "$box" 2 0 review/$n-zone.png > /dev/null
done
$CV tools/stills.py > checks/stills.txt
$CV tools/rest.py > checks/rest.txt
for n in $ALL; do
  box=$($CV -c "import json; b=json.load(open('zones/$n.json'))['zoneBoxAboutOrigin']; print(','.join(str(v) for v in b))")
  $BAKE -I $T/loopdiff.py "$W/$n" "$(src $n)" review/$n-loopdiff --allow "$box" > review/$n-loopdiff.txt
  $BAKE -I $T/holes.py "$(src $n)" > checks/$n-holes-before.txt
  $BAKE -I $T/holes.py "$W/$n" > checks/$n-holes-after.txt
done
for n in $ALL; do
  args=$($CV -c "import sys; sys.path.insert(0, 'tools'); from config import LOOPCFG as L; c=L['$n']; print('--box', ','.join(map(str, c['track_box'])), '--fit', ','.join(map(str, c['track_fit'])))")
  $BAKE -I $T/torsotrack.py "$(src $n)" checks/torsotrack-$n-before $args > checks/torsotrack-$n-before.txt &
  $BAKE -I $T/torsotrack.py "$W/$n" checks/torsotrack-$n-after $args > checks/torsotrack-$n-after.txt &
done; wait
echo done
