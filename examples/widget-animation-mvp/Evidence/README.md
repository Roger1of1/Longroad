# Playback evidence

- `validation.json`: checks from the original local iPhone build and installation.
- `native-app-measurement.json`: pose classification and timestamps from a short
  iOS 26.2 simulator **in-app** recording. The settled window measured 164 pose
  transitions in 5.475 seconds, approximately 29.95/s.
- `simulator-app.png`: the native in-app preview, not a Home Screen screenshot.

Full videos and intermediate CoreText render PNGs are omitted from this example.
`Tools/validate_fonts.swift` can regenerate the font renders on macOS. The optional
`Tools/analyze_native_recording.py` requires NumPy, Pillow, ffmpeg/ffprobe, those
font renders and the original recording at `Evidence/native-app-2d.mp4`; it is
calibrated to that recording's iPhone 17 Pro simulator layout. Its pixel crop and
time window must be adjusted for a different capture. The preserved JSON is an
earlier observation, not a new physical Home Screen frame-rate measurement.

The standalone example in this branch was also built for the simulator with no
signing team configured, all 30 fonts rendered in CoreText, and its portable
source exporter reproduced the 30 checked-in source frames pixel-for-pixel.
