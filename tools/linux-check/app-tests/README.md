# The Mac-only tests, run on Linux

`run.sh` builds AppCore, AppPresentation, WidgetCore, SceneRendering, InspectCore, Ingestion and WhoopClient with their tests from the
repository's own sources and runs them on Linux, against stand-ins for Apple's frameworks that work as far as the tests need them. The
type check beside it ([app-typecheck](../app-typecheck/README.md)) says that the code compiles; this says that it does what its tests
expect.

It was made on 28 December 2026, when a branch 500 commits long went to the Mac for the first time: nothing had run these packages' 2,800
tests since the Mac's round of 18 December. In its first hour the tool found five red ones, which would have cost another round (half an
hour of Roger's Mac), and the second of the two compile errors that round stopped at.

## Run

Needs the Linux Swift 6.2 toolchain at `/opt/swift-root` (`tools/linux-check/setup-swift.sh`, which also installs SQLite's header), python3
and rsync.

```sh
tools/linux-check/app-tests/run.sh                                         # everything, about 8 minutes the first time on 4 cores
tools/linux-check/app-tests/run.sh AppCoreTests                            # one target
tools/linux-check/app-tests/run.sh AppCoreTests.PrivacyPolicyContentTests  # one suite, or one test: .../<function>()
```

Run it before a Mac round that follows changes in those packages, with the type check. `tools/check.sh --full` runs both.

The package is laid out in `.build/app-tests` (git-ignored; `APP_TESTS_DIR` moves it) as links to the checkout, so an edit is seen at the
next run and only what changed is built again. Every target runs in a process, a home folder and a temporary folder of its own. The logs
are in `.build/app-tests/logs/`.

## Reading the result

The last line counts the tests, the known gaps and what is to look at; exit status 0 means that nothing is.

- `FAIL`: a test that is not in [known-gaps.txt](known-gaps.txt). Take it for a real finding until the cause is read: first the test's
  expectation against the app, then the stand-in's behaviour against Apple's.
- `CRASH`: the process ended without results; the last test it had begun is named. A stand-in that only declares ends in `fatalError()`:
  give it a body.
- `GAP CLOSED`, `GAP GONE`: a listed test passes, or no longer exists. Take the line out.
- `NO TEST`: no test has the name you typed.

A line is added to `known-gaps.txt` only when the cause is the stand-ins' or Linux's and the line can name it.

## What a pass is worth

The logic above the frameworks: settlement, readouts, reports, the experiment, words, timelines, geometry, the order of calls. Not:

- **pictures.** There is no renderer. A picture file is read for its size, and a `CGContext` fills and copies whole pixels, no more; the
  16 tests that look at SwiftUI's drawing are the Mac's (listed);
- **the store.** `SwiftData` here keeps rows in memory: no file, no migration, no unique column, no change history. StorageTests are not
  in the package;
- **fonts.** There is no CoreText (and `canImport(CoreText)` says so), so a line's width in the system font is measured on the Mac only;
- **the system's own behaviour**: files left out of a backup, a keychain that is locked, notifications, background tasks, HealthKit's
  answers, threads with small stacks;
- **what only the Mac's compiler rejects.** The stand-ins' declarations are hand-written ([Keeping the stubs
  honest](../app-typecheck/README.md#keeping-the-stubs-honest)); one kind it cannot see at all, a default argument that names a value of
  CoreGraphics, has a check of its own (`tools/repo-check`, `defaults`).

The Mac's round stays the one that counts.

## How it is put together

- [Package.swift.linux](Package.swift.linux) is the manifest: the stand-ins, the packages and seven test targets. A new dependency between
  packages in the repository's `Package.swift` is added here too.
- The stand-ins are the type check's (`../app-typecheck/stubs/`), one set for both. Those of SwiftData, `os`'s locks, Security (a keychain
  in memory), CryptoKit (SHA-256, AES-256-GCM), CommonCrypto (PBKDF2), CoreGraphics' transforms and bitmap, and SwiftUI's environment,
  state and bindings work; the others only declare.
- Storage is prepared by `../app-typecheck/prep-storage.py --run`, which expands SwiftData's macros and gives every column a computed
  property, as the real macro does. `*Previews.swift` is left out (`#Preview` is Xcode's).
- [judge.py](judge.py) compares Swift Testing's results by test with the list of gaps (its own tests: `tests/`, run by
  `../python-tests.sh`).
