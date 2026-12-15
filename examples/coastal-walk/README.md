# Coastal walk

**Recommended visual approach for Longroad, 14 December 2026.** Use a quiet watercolor setting with one distant landmark. Let each step move the road. Let the foreground pass faster than the slope. Keep the scarf and the coat as the clearest color accents. The iOS example and the movement study are independent of the shipping targets.

**Character reference** · Follow [Three ages, v4](../../docs/ui-artist/three-ages/) for new artwork. This example still plays earlier drawings for motion review.

## Two ways to review

**1. Review the gesture timing at three ages.** From the repository root, run the following command. Open [the local motion study](http://127.0.0.1:8843/examples/coastal-walk/MotionLab/) in a current browser on that computer. The study reads the checked-in frames from the local checkout. Stop the server with Control-C.

```sh
python3 -m http.server 8843 --bind 127.0.0.1
```

Pause, seek and toggle **Include gestures** at the same timestamp. Compare the child at 3.4 s, adult at 6.5 s and older man at 8.7 s. Reduced Motion starts paused. The preview stops when the tab is hidden. Its 12-second sequence compresses three independent examples into one review. These are scripted changes for comparison. The feature would respond to a genuine event in the app. See [Motion direction](MOTION.md) for the asset audit and suggested order of work.

**2. Check the App and the two widget sizes.** Open SceneryLab.xcodeproj in Xcode 16 or later. Select SceneryLab and an iPhone simulator with iOS 17 or later. The sample app is called Road Lab. Tap the replay control to see the camera catch up. In the widget tab, the switch controls only the in-app preview. On a device, choose your signing team for both targets and unique bundle IDs if needed.

Use full color. On the Home Screen, add the same-sized A and B from Road Lab. A is a still control. B starts with a still and requests the moving layer in the next entry. Check the first few seconds, the four-second seam, the road at a planted shoe, lock and unlock, Reduce Motion, tint, large text and Low Power Mode. Look for blank or black frames, exposed digits, doubled limbs and stalled progress. A successful installation alone proves none of these.

The native sample retains the adult designs of the reviewed MVP. App and widget use different animation takes. The separate three-age study uses the branch's current drawn Home clips. The scenery is concept art for review, including an AI-generated distant watercolor plate. The release artwork still needs illustration review. The example never reads HealthKit, changes the user's state, or links its resources into Longroad.

## How motion is divided

- [App](App/CoastalWalk.swift) uses a 12-second Canvas shot with a 30 Hz maximum clock and 15 drawings per second. Relative to the road, the bay moves at 0.061, the low dunes at 0.29 and the front bank at 1.18. Starting with a little room for the figure to advance makes the camera follow the traveler. At rest the camera stops.
- [Widget](Shared/WalkInk.swift) uses the existing Longroad timer-font experiment. The lighthouse stays fixed so it cannot jump back every four seconds. The 20 lanes share one shutter font. Each visible glyph contains the figure and moving terrain. The two widget families crop that same layer. The design target is ten frames per second, with 40 frames per cycle. The layer is 560 × 166 source pixels. At a normal step, the nearest integer shifts left are 6, 9 and 11 pixels per frame in the dunes, road and front bank respectively. [Measurements](Validation/registration.json) include the wrap.
- [Static fallback](Widget/RouteWidget.swift) covers the snapshot, Reduce Motion and unavailable fonts. A tinted or dimmed widget shows a simple mark. If timers are throttled, B may stall. For distribution, retain a good still and validate the cost of the moving path independently. [Apple's widget animation documentation](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities) and [dynamic dates](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates) describe the supported features.

## Checks

From this folder, the first test needs Python 3, the second needs fontTools and the third needs Node 18 or newer. The last command reads the existing repo assets. It checks both variants at 120 samples per second and does not make an iOS timing claim.

```sh
python3 Tools/check-project.py
python3 Tools/verify-fonts.py
node MotionLab/test.cjs
```

Optional checks use Linux HarfBuzz for Tools/shaping-linux.py, or the existing development installation of sharp for Tools/measure.cjs after running `python3 Tools/verify-fonts.py extracted`. No npm dependency is required for the viewer or the native targets.

On a Mac, each command below makes and keeps a fresh iPhone simulator for evidence. It uses XCTest with English SpringBoard menus and exports screenshots. If system menus change, place A and B manually and inspect the actual screen.

```sh
bash Run-Simulator.command small
bash Run-Simulator.command medium
```

[Offline results](Validation/) cover the resource graph, the font schedule and ground travel. Xcode compilation, Core Text, SpringBoard cadence, memory and energy on iPhone remain unverified.
