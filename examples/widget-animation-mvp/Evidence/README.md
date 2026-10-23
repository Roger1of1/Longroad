# Playback evidence

- `validation.json`: checks from the original local iPhone build and installation.
- `native-app-measurement.json`: pose classification and timestamps from a short
  iOS 26.2 simulator **in-app** recording. The settled window measured 164 pose
  transitions in 5.475 seconds, approximately 29.95/s.
- `simulator-app.png`: the native in-app preview, not a Home Screen screenshot.
- `slope-contact-report.json`: output of `Tools/check_contact.mjs --json` for the
  signed-slope walk/run rig (22 cases, all passing).
- `slope-banks/*.png`: 30-frame contact sheets of the 8 feasibility-spike banks
  (walk 0°, +5°, +11° cloudy, +18° rain, −8°; run 0°, +11°, −8° cloudy), re-exported
  on 23 October 2026 after the road-mark speed fix. Not installed in the app.
- `slope-banks/scene-catalog.json`: the bank catalog written by
  `bake_runner_fonts.py --catalog` (font names and bytes per bank; the installed
  fixed runner is listed as a `legacy` size reference).
- `slope-banks/memory.json`: decoded-memory and font-byte figures per bank from
  `configure_resources.py --catalog`.

Full videos and intermediate CoreText render PNGs are omitted from this example.
`Tools/validate_fonts.swift` can regenerate the font renders on macOS. The optional
`Tools/analyze_native_recording.py` requires NumPy, Pillow, ffmpeg/ffprobe, those
font renders and the original recording at `Evidence/native-app-2d.mp4`; it is
calibrated to that recording's iPhone 17 Pro simulator layout. Its pixel crop and
time window must be adjusted for a different capture. The preserved JSON is an
earlier observation, not a new physical Home Screen frame-rate measurement.

The standalone example in this branch was also built for the simulator with no
signing team configured, and all 30 fonts rendered in CoreText. On the machine
and browser build that produced them, the source exporter reproduced the 30
checked-in source frames pixel-for-pixel. Frame pixels depend on the browser
build: on the Linux Chromium used in the 22 October 2026 spike, a re-export
differed by up to about 11,800 pixels per frame (see
docs/research/2026-10-22-widget-animation-feasibility.md, section 3).
