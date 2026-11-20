# Uploaded builds

Every build uploaded to App Store Connect, one row each, newest last. `tools/generate-project.sh` reads the first column: the
largest whole number in it is the floor, and a new build number at or below it is refused for an upload
(`LONGROAD_REQUIRE_UPLOADABLE=1`, which `tools/testflight-upload.sh` sets) and only warned about otherwise (simulator and test
builds). So add the row in the commit that records the upload; `tools/testflight-upload.sh` prints it.

Build numbers (8 November 2026): `LONGROAD_BUILD_NUMBER` when set, else Xcode Cloud's `CI_BUILD_NUMBER`, else the commit count
of HEAD in a full clone (a shallow clone is refused: it once counted 1025 where the Mac counted 1429). Internal builds add `.1`
and Beta builds `.2` (`project.yml`). All uploads so far are version 1.0.0.

| Build | Variant (scheme) | Commit | Date | Result |
|---|---|---|---|---|
| 871 | Release (`Longroad`) | `main` | 26 October 2026 | Refused by App Store Connect's validation: no `NSHealthUpdateUsageDescription` (progress, "TestFlight upload") |
| 872 | Release (`Longroad`) | `bd95f0c` (`claude/gifted-ride-wodtmy`) | 27 October 2026 | Uploaded from Xcode's Organizer |
| 917 | not recorded | not recorded | not recorded | Uploaded |
| 918 | not recorded | not recorded | not recorded | Uploaded |
| 945.2 | Beta (`Longroad Beta`) | not recorded | not recorded | Uploaded |
| 1446.2 | Beta (`Longroad Beta`) | `1f5319ed` | 3 November 2026 | Uploaded from the Organizer (TestFlight Internal Only) after the command-line export failed without an App Store Connect account |
| 1567.2 | Beta (`Longroad Beta`) | `7f087506` (`main`, Roger1of1/Longroad#5) | 9 November 2026 | Archived with `tools/testflight-upload.sh --archive-only` (no API key on the Mac), uploaded from the Organizer (TestFlight Internal Only); VALID, in beta testing for the internal groups `myself` and `team`, testers notified automatically |
| 1594.2 | Beta (`Longroad Beta`) | `ed94b617` (`claude/sleepy-meitner-fcf9up`) | 9 November 2026 | Archived with `tools/testflight-upload.sh --archive-only`, uploaded from the Organizer (TestFlight Internal Only); VALID, in beta testing for the internal groups `myself` and `team`, testers notified automatically. Not a merge into `main`: the work branch after the full Mac round on `59bff0a3` |
| 1780.2 | Beta (`Longroad Beta`) | `2d127e99` (`claude/sleepy-meitner-fcf9up`; validated on the Mac at `6efc4e73`, the difference a progress note) | 12 November 2026 | Archived with `tools/testflight-upload.sh --archive-only`, uploaded by Roger from the Organizer (TestFlight Internal Only) at 22:53 Seattle time; VALID, in beta testing for the internal groups, auto-notify on |
| 1826.2 | Beta (`Longroad Beta`) | `a8348c23` (`claude/sleepy-meitner-fcf9up`; the drawn-figure widget prototype, before product v3 was merged) | 17 November 2026 | Archived with `tools/testflight-upload.sh --archive-only` (targeted Mac tests green at `a8348c23`, the harness: 6 drawings in the Beta widget), uploaded by Roger from the Organizer (TestFlight Internal Only). "Upload completed with warnings": built with the iOS 26.2 SDK (Xcode 26.3); from April 2027 App Store Connect takes only builds made with the iOS 27 SDK (Xcode 27) |
| 1953.2 | Beta (`Longroad Beta`) | `48a269cf` (`claude/sleepy-meitner-fcf9up`; product v3 merged, its 5 UI fixes, the drawn prototype's walk and stand loops) | 17 November 2026 | Archived with `tools/testflight-upload.sh --archive-only` (close-out green at `0bd392e2`: 5,325 tests, 0 warnings in all four configurations, the harness: 61 fonts registered in the Beta widget), uploaded by Roger from the Organizer (TestFlight Internal Only), the same SDK warning as 1826.2. Roger: the widget still does not move on his phone |
| 1962.2 | Beta (`Longroad Beta`) | `8ed0438a` (`claude/sleepy-meitner-fcf9up`; the widget MVP: a diagnostic line, motion in every Home Screen style, the "motion test (MVP)" widget, loops for all six drawings, the loop fonts in the app too; Release clean of `LRDrawn` since `29b2aef4`) | 18 November 2026 | Close-out green at `29b2aef4` (5,331 tests, 0 warnings in all four configurations, the harness clean; both widgets moved on the simulator at `fda82c0e`), archived with `tools/testflight-upload.sh --archive-only`, uploaded by Roger from the Organizer (TestFlight Internal Only), the same iOS 26.2 SDK warning |
| 1970.2 | Beta (`Longroad Beta`) | `a9fa0d2b` (`claude/sleepy-meitner-fcf9up`; the loops baked at 3x and drawn pixel for pixel, the prototype's light picture) | 18 November 2026 | Close-out green at `940c5288`, archived with `tools/testflight-upload.sh --archive-only`, uploaded by Roger from the Organizer (TestFlight Internal Only), the same iOS 26.2 SDK warning. Roger: the motion test walks and is sharp, but never changes action |
| 1975.2 | Beta (`Longroad Beta`) | `b63d512e` (`claude/sleepy-meitner-fcf9up`; the first multi-second sequences: walk-stop-stretch and the tired yawn, 12 fps) | 19 November 2026 | Close-out green at `7da97d3e`, both widgets changed action on the simulator, archived with `tools/testflight-upload.sh --archive-only`, uploaded by Roger from the Organizer (TestFlight Internal Only), the same SDK warning. Roger: the motion test flickers badly, the prototype's yawn too |
| 1980.2 | Beta (`Longroad Beta`) | `1e05265c` (`claude/sleepy-meitner-fcf9up`; relay lanes at 10 fps, `7b4ff08d`, against the flicker) | 19 November 2026 | Timed simulator check IN ORDER at `7b4ff08d` (88 of 88), close-out green at `6bb6a21b` (5,339 tests, 0 warnings in all four configurations, the harness clean, 343 fonts), archived with `tools/testflight-upload.sh --archive-only`, uploaded by Roger from the Organizer (TestFlight Internal Only), the same iOS 26.2 SDK warning |

Not listed: `1.0.0 (1025.2)`, which progress records as being archived from `a6fe3d91` on 3 November 2026. 1025 is what a
shallow clone counts for that commit (a full clone, like the Mac's, counts about 1429), so the number that reached App Store
Connect is uncertain; it is below the floor either way.
