# Animation implementation handoff

Roger clarified the ownership boundary: the receiving Claude agent already owns
scene meanings and health logic. This handoff covers the animation mechanism,
source modification points, and required variation in slope, background, body/age
appearance and posture.

Read **[ANIMATION_HANDOFF.md](ANIMATION_HANDOFF.md)** for the full technical handoff.
Coordinate the rendering adapter with the existing health/scene logic. No new
health interpretation or thresholds are prescribed by this package.

The installed MVP remains a fixed layered 2D runner. The parameterized native
catalog and triggered scene selection are integration work, not completed features.
