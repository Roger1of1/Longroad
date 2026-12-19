# Mac checks at 63f4ba13 (20 November 2026)

- `tools/mac-close-out.sh --skip-replay --skip-tests --with-app` (results commit `958527c2`): app and widget Debug, Release,
  Internal and Beta BUILD SUCCEEDED, 0 warnings each; release harness clean (Release: 40 needles absent, no drawn-figure file;
  Internal and Beta: drawn-loops.json and its 283 fonts in the widget and the app, each registered and named as its file).
- `swift test --no-parallel --filter "SceneDrawnFigureTests|SceneRenderingPackageTests|WidgetCoreTests|BuildVariantGuardTests"`:
  119 tests in 19 suites passed.
- `tools/widget-sim-check.sh` (at `958527c2`, the same app code): CHECK PASSED. Motion test 38 distinct pictures, 4 changes of
  action, 0 blank; prototype 40, 4 changes of action, 0 blank; the prototype's figure drawn under its veil in every screenshot.
- `timed_check.py`: 82 of 82 judged screenshots agree with the sequence's phase, 0 blank, IN ORDER.
- The flicker itself shows only on the phone: the simulator redraws every timer together.
