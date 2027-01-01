# Uploaded builds

Every build uploaded to App Store Connect, one row each, newest last. `tools/generate-project.sh` reads the first column: the
largest whole number in it is the floor, and a new build number at or below it is refused for an upload
(`LONGROAD_REQUIRE_UPLOADABLE=1`, which `tools/testflight-upload.sh` sets) and only warned about otherwise (simulator and test
builds). So add the row in the commit that records the upload; `tools/testflight-upload.sh` prints it. Keep the cells short:
what happened around a build goes under [Notes](#notes), by build number.

Build numbers (8 November 2026): `LONGROAD_BUILD_NUMBER` when set, else Xcode Cloud's `CI_BUILD_NUMBER`, else the commit count
of HEAD in a full clone (a shallow clone is refused: it once counted 1025 where the Mac counted 1429). Internal builds add `.1`
and Beta builds `.2` (`project.yml`). All uploads so far are version 1.0.0. Dates are Seattle dates. "Organizer" means Roger
uploaded the archive from Xcode's Organizer as "TestFlight Internal Only", because the Mac has no App Store Connect API key.

| Build | Variant (scheme) | Commit | Date | Result |
|---|---|---|---|---|
| 871 | Release (`Longroad`) | `main` | 26 October 2026 | Refused (validation) |
| 872 | Release (`Longroad`) | `bd95f0c` | 27 October 2026 | Uploaded (Organizer) |
| 917 | not recorded | not recorded | not recorded | Uploaded |
| 918 | not recorded | not recorded | not recorded | Uploaded |
| 945.2 | Beta (`Longroad Beta`) | not recorded | not recorded | Uploaded |
| 1446.2 | Beta (`Longroad Beta`) | `1f5319ed` | 3 November 2026 | Uploaded (Organizer) |
| 1567.2 | Beta (`Longroad Beta`) | `7f087506` | 9 November 2026 | Uploaded (Organizer), in beta testing |
| 1594.2 | Beta (`Longroad Beta`) | `ed94b617` | 9 November 2026 | Uploaded (Organizer), in beta testing |
| 1780.2 | Beta (`Longroad Beta`) | `2d127e99` | 12 November 2026 | Uploaded (Organizer), in beta testing |
| 1826.2 | Beta (`Longroad Beta`) | `a8348c23` | 17 November 2026 | Uploaded (Organizer), SDK warning |
| 1953.2 | Beta (`Longroad Beta`) | `48a269cf` | 17 November 2026 | Uploaded (Organizer), SDK warning |
| 1962.2 | Beta (`Longroad Beta`) | `8ed0438a` | 18 November 2026 | Uploaded (Organizer), SDK warning |
| 1970.2 | Beta (`Longroad Beta`) | `a9fa0d2b` | 18 November 2026 | Uploaded (Organizer), SDK warning |
| 1975.2 | Beta (`Longroad Beta`) | `b63d512e` | 19 November 2026 | Uploaded (Organizer), SDK warning |
| 1980.2 | Beta (`Longroad Beta`) | `1e05265c` | 19 November 2026 | Uploaded (Organizer), SDK warning |
| 2056.2 | Beta (`Longroad Beta`) | `266dacd4` | 20 November 2026 | Uploaded (Organizer), SDK warning |
| 2062.2 | Beta (`Longroad Beta`) | `2037833e` | 20 November 2026 | Uploaded (Organizer), SDK warning |
| 2153.2 | Beta (`Longroad Beta`) | `b94b954b` | by 25 November 2026 | Uploaded (Organizer) |
| 2171.2 | Beta (`Longroad Beta`) | `c6f4f34d` | by 27 November 2026 | Uploaded (Organizer) |
| 2233.2 | Beta (`Longroad Beta`) | `093b23f9` | by 30 November 2026 | Uploaded (Organizer) |
| 2258.2 | Beta (`Longroad Beta`) | `49332d05` | by 2 December 2026 | Uploaded (Organizer) |
| 2316.2 | Beta (`Longroad Beta`) | `9d384bfa` | by 28 December 2026 | Uploaded (Organizer), SDK warning |
| 2343.2 | Beta (`Longroad Beta`) | `cb9597f3` | by 28 December 2026 | Uploaded (Organizer), SDK warning |
| 2905.2 | Beta (`Longroad Beta`) | `1499c667f` (`claude/clear-first-minute`) | 29 December 2026 | Uploaded from the Organizer (TestFlight Internal Only) |
| 2932.2 | Beta (`Longroad Beta`) | `23f07fa1a` (`claude/clear-first-minute`) | by 1 January 2027 | Uploaded from the Organizer (TestFlight Internal Only) |

Every commit since 1594.2 is on the work branch `claude/sleepy-meitner-fcf9up`; 1567.2's `7f087506` is `main` at
Roger1of1/Longroad#5; 872's `bd95f0c` is on `claude/gifted-ride-wodtmy`. "SDK warning": App Store Connect's "Upload completed
with warnings", because the build used the iOS 26.2 SDK (Xcode 26.3); from April 2027 it takes only builds made with the iOS 27
SDK ([xcode27-upgrade-and-energy.md](xcode27-upgrade-and-energy.md)).

## Notes

- **871:** App Store Connect's validation refused it: no `NSHealthUpdateUsageDescription` (progress history, "TestFlight
  upload").
- **917, 918, 945.2:** uploaded between 27 October and 3 November 2026 and not written down at the time. Their commits cannot be
  worked out afterwards from a shallow clone's commit counts, so the cells stay "not recorded"; they still count for the floor.
- **1446.2:** uploaded from the Organizer after the command-line export failed without an App Store Connect account.
- **1567.2:** archived with `tools/testflight-upload.sh --archive-only`; VALID, in beta testing for the internal groups `myself`
  and `team`, testers notified automatically.
- **1594.2:** as 1567.2. Not a merge into `main`: the work branch after the full Mac round on `59bff0a3`.
- **1780.2:** validated on the Mac at `6efc4e73` (the difference to `2d127e99` is a progress note); uploaded by Roger at 22:53;
  VALID, in beta testing, auto-notify on.
- **1826.2:** the drawn-figure widget prototype, before product v3 was merged. Targeted Mac tests green at `a8348c23`; the
  release harness found 6 drawings in the Beta widget.
- **1953.2:** product v3 merged, its 5 UI fixes, the drawn prototype's walk and stand loops. Close-out green at `0bd392e2`
  (5,325 tests, 0 warnings in all four configurations, 61 fonts registered in the Beta widget). Roger: the widget still did
  not move on his phone.
- **1962.2:** the widget MVP: a diagnostic line, motion in every Home Screen style, the "motion test (MVP)" widget, loops for all
  six drawings, the loop fonts in the app too; Release clean of `LRDrawn` since `29b2aef4`. Close-out green at `29b2aef4`
  (5,331 tests, 0 warnings, the harness clean); both widgets moved on the simulator at `fda82c0e`.
- **1970.2:** the loops baked at 3x and drawn pixel for pixel, the prototype's light picture. Close-out green at `940c5288`.
  Roger: the motion test walks and is sharp, but never changes action.
- **1975.2:** the first multi-second sequences (walk-stop-stretch and the tired yawn, 12 fps). Close-out green at `7da97d3e`;
  both widgets changed action on the simulator. Roger: the motion test flickers badly, the prototype's yawn too.
- **1980.2:** relay lanes at 10 fps against the flicker (`7b4ff08d`). Timed simulator check IN ORDER at `7b4ff08d` (88 of 88);
  close-out green at `6bb6a21b` (5,339 tests, 0 warnings in all four configurations, the harness clean, 343 fonts). Not yet
  seen on Roger's phone.
- **2153.2, 2171.2, 2233.2:** added on 30 November 2026; their rows were not written when Roger uploaded them. Each is known
  as uploaded because Roger used it from TestFlight on his phone and reported on it: 2153.2 on the evening of 25 November
  (the widget's first seconds, the walk, the handle, the notes; D-UI-22), 2171.2 on 27 November (the drawn widgets' slow
  start), 2233.2 on 30 November (the Notebook running off the screen). The dates are those reports, so "by". 2171.2 and 2233.2
  were archived from the commits in their rows (progress, 26 and 29 November). 2153.2's archive was not written down: its
  commit is the one commit of the work branch that the Mac's full clone counts as 2153. That was worked out in a shallow clone,
  whose counts run 642 below the Mac's for each commit checked (`2037833e` 2062, `b02b1d52` 2151, `c6f4f34d` 2171,
  `093b23f9` 2233, `1f3dac45` 2245). It is the subset round's review note of 24 November, two commits after `b02b1d52`, whose
  archive (2151.2) failed on the Mac's full disk.
- **2258.2:** the scene Home's figure from the drawn frames and its notes removed (D-UI-23), archived from the green round's
  results commit `49332d05` (1 December 2026: 5,489 tests, 0 warnings, the UI suite green). Roger said on the morning of 2
  December that it was uploaded and that he had seen problems on it, which another session took up that night (progress, 2
  December: the line over the drawn widget's figure, the still seat, the scarf, the slopes, then the ground contact). Whether
  2245.2, archived on 30 November, was uploaded is not recorded.
- **2316.2 and 2343.2: known from the Mac, not from the days themselves.** The Mac's reports of the night of 28 December 2026 show both archives with App Store Connect's own answer in
  them ("Uploaded with warnings", the SDK's), so both were uploaded; on which day is not recorded. 2316.2 (`9d384bfa`) was archived at 07:25 on 7 December: the head of the night of 6 December, before
  the widget's fix of that morning, Three Ages v4 and the two changes to the widgets' gallery. 2343.2 (`cb9597f3`) was archived on 18 December, with all of those. Until that night this list and progress
  said that neither had an upload on record.
- **2932.2:** archived at 10:40 on 30 December 2026 for the widget that stood still on Roger's phone in 2905.2, after the simulator check had seen the real
  widget walk for a whole minute (`9b0fce02`). Roger said on the afternoon of 1 January 2027 that it is uploaded, and minutes later that the
  widget moves on the phone ("现在组件能动了"), with faults in how it moves (progress, 1 January 2027). Made before the mends of 30 December: in
  "How it works" a touch on the person still does nothing.
- **Archived, not uploaded:** 2290.2 (`0db3657b`, 3 December 2026; Roger skipped it on 6 December). No build 2332.2 exists: progress spoke of one, archived on 17 December, for two days, and no archive was
  made that day or the next (progress, the night of 18 December).
- **Not listed: `1.0.0 (1025.2)`,** which progress records as being archived from `a6fe3d91` on 3 November 2026. 1025 is what a
  shallow clone counts for that commit (a full clone, like the Mac's, counts about 1429), so the number that reached App Store
  Connect is uncertain; it is below the floor either way.

## Tags (proposed, none created)

The outside review of 19 November 2026 (D-11) suggested a git tag for every upload, so that a build's commit is found without
this table. Proposed: `testflight/<build>` on the commit in the table, for example `testflight/1980.2` on `1e05265c`, from
1446.2 on (the earlier ones have no recorded commit or are not on a kept branch). Pushing tags is a publication and needs
Roger's go (CLAUDE.md). When he gives it, from a full clone:

```sh
for row in 1446.2:1f5319ed 1567.2:7f087506 1594.2:ed94b617 1780.2:2d127e99 1826.2:a8348c23 1953.2:48a269cf \
           1962.2:8ed0438a 1970.2:a9fa0d2b 1975.2:b63d512e 1980.2:1e05265c; do
  git tag -a "testflight/${row%%:*}" "${row##*:}" -m "TestFlight 1.0.0 (${row%%:*})"
done
git push origin 'refs/tags/testflight/*'
```

After that, `tools/testflight-upload.sh` could print the tag command beside the row it prints.
