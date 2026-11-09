# Xcode Cloud: the weekend check

A scheduled Xcode Cloud workflow builds the app and runs its tests on Apple's machines every weekend, so a break shows up by
email before the next Mac round. It complements the Mac close-out (`tools/mac-close-out.sh`, CLAUDE.md "Build and validation"),
which stays the validation before a merge: the slow suite (`DV_SLOW_TESTS=1`), the three shipping builds with zero warnings,
the release harness, replay, and the results committed back to the branch are only there.

Xcode Cloud is Apple's service, part of the developer membership (25 compute hours a month at no extra cost, checked 31 October
2026); it adds no package or SDK to the repository. The code stays on GitHub: Xcode Cloud clones it for each run and reports
back as a check on the commit. Workflows are configured in Xcode or App Store Connect, not in the repository, so the one-time
setup below is done by Roger with his Apple and GitHub accounts.

## What the repository provides

- `ci_scripts/ci_post_clone.sh`: `Longroad.xcodeproj` is generated from `project.yml` and never committed, so right after the
  clone the script installs XcodeGen with Homebrew and runs `tools/generate-project.sh`.
- `ci_scripts/ci_post_xcodebuild.sh`: after a test action's build for testing, it runs `swift test --no-parallel` on the macOS
  host, the same package tests as the Mac close-out (a failing test fails the run). Workflow environment variables:
  `LONGROAD_PACKAGE_TESTS=0` skips them; `DV_SLOW_TESTS=1` runs the full suite (about 15 minutes more). For one run only,
  `LONGROAD_WRITE_STORE_FIXTURE`, `LONGROAD_STORE_FIXTURE_NAME` and `LONGROAD_STORE_FIXTURE_PRINT=1` make the package tests
  write a fixture store with this Xcode and print it into the log (research ST-2). The steps, and how to rebuild the files from
  the downloaded log, are in `Tests/StorageTests/Fixtures/README.md`. A workflow whose name contains "store fixture" does this
  by itself after a Build action and runs only the `StorageTests` target (about ten minutes, no UI tests).
- The `Longroad` scheme's test action runs the UI tests (`LongroadUITests`); the `LongroadKit-Package` scheme lists all 20
  package test targets (`ProjectSchemeGuardTests` keeps it so).

## Set up on 1 November 2026

Roger accepted Apple's updated Program License Agreement (Xcode Cloud refuses a product until the Account Holder has), granted
the Xcode Cloud GitHub app access to `Roger1of1/Longroad` only, and created the workflow **weekend full check**: a weekly
schedule on `claude/sleepy-meitner-fcf9up` (until the merge into `main`), Xcode **Latest Release** (27.1 that day), one action
**Test - iOS** (scheme `Longroad`), and **Notify - Failures** by email (no email on success). Build 1 was started by hand the same
day. Latest Release is kept on purpose: Roger's Mac validates Xcode 26.3, and Xcode Cloud previews Xcode 27, which 1.0 is to be
built with (`docs/release/xcode27-upgrade-and-energy.md`) and which the Mac cannot run until macOS is upgraded; a failure there
that the Mac round does not show is a toolchain change to look at before the upgrade.

## Automatic checks (Roger, 1 November 2026: "我参与的越少，之后自动化越多越好")

A scheduled Claude routine reads Xcode Cloud's results through the App Store Connect API, fixes what failed on the work branch,
starts the next build itself and reads it again, with no screenshots from Roger. `tools/xcode-cloud.py` does the API side
(standard library and the system `openssl`; `python3 -I tools/xcode-cloud.py --help`): `runs`, `show RUN` (actions, issues,
failing tests), `logs RUN` (downloads the log bundles and prints the end of the custom scripts' logs and every error line),
`start --branch B`, and `selftest`. Its API fields follow Apple's App Store Connect API reference; the first run against the live
API checks them.

**Roger's one-time setup:**

1. App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → **+**: name `Longroad Claude CI`,
   access **Developer** (enough to read and start Xcode Cloud builds; App Manager if the API answers 403). Download the `.p8` (it
   can be downloaded once) and note the Key ID and the Issuer ID.
2. In this cloud environment's settings (the environment menu in the session's title bar → Edit):
   - Network access: add `api.appstoreconnect.apple.com` under Allowed domains (keep "Allow package managers" ticked). The log
     bundles download from another Apple host; `logs` names it if it is blocked, and that host is added the same way.
   - Secrets (Network secrets, or environment variables): `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_PRIVATE_KEY` (the whole `.p8`
     text, its BEGIN and END lines included). A new session reads them, not one already running. The tool also takes
     `ASC_PRIVATE_KEY_PATH`, the path of the `.p8` file, for a key kept as a file outside the repository (Roger gave the session
     the file on 1 November 2026). The key never goes into the repository.

**The routine's rules:** it works only on `claude/sleepy-meitner-fcf9up` (never `main`: merging still needs Roger's word); it
starts a build only when the branch has commits the latest build did not include, or after pushing a fix; it tries one problem at
most three times, then stops and writes what it found in `docs/progress.md`; fixes are validated on Linux first (the Linux check
and the app type-check), as any other change.

## One-time setup (about 10 minutes, on the Mac)

1. Open the project:

   ```sh
   cd ~/Longroad && git fetch origin && git checkout claude/sleepy-meitner-fcf9up && git pull --rebase && tools/generate-project.sh && open Longroad.xcodeproj
   ```

2. In Xcode, open the Report navigator (⌘9), choose **Cloud**, then **Get Started** (in some Xcode versions: **Integrate →
   Create Workflow**). Choose the product **Longroad**.
3. When Xcode asks for access to the repository, allow it: GitHub opens and installs the Xcode Cloud app; grant it only
   `Roger1of1/Longroad`.
4. **Edit Workflow**:
   - **Name:** `Weekend full check`.
   - **Start Conditions:** delete **Branch Changes** (otherwise every push runs and uses the hours); add **On a Schedule**,
     branch `claude/sleepy-meitner-fcf9up` (after the merge into `main`: `main`), weekly on Saturday at 09:00; if only one day
     can be picked, add a second schedule for Sunday.
   - **Environment:** Xcode **Latest Release** (see above for why not the Mac's 26.3).
   - **Actions:** delete **Archive**; add **Test**, scheme `Longroad`, an iPhone 17 Pro simulator (any recent iPhone if that one
     is not offered).
   - **Post-Actions:** **Notify**, **Only on failure**, Roger's email.
   - **Save**.
5. Start the first run by hand: right-click the workflow, **Start Build**, the same branch.

## Reading a run

- Xcode: ⌘9 → **Cloud**: each run, its logs, failing tests and UI-test screenshots. The commit on GitHub gets a check.
- The log of the **Test** action shows `== swift test --no-parallel` when the package tests ran. If it shows
  `ci_post_xcodebuild: action '…', no package tests after it` and never the `==` line, the action name Xcode Cloud passes has
  changed: tell Claude.
- The bitwise fingerprint tests hold macOS constants; a fingerprint failure on Xcode Cloud only (green on Roger's Mac) points to
  a different macOS math library there, not to a code change.

## Cost

A run is expected to take about an hour (first runs are slower). Two weekend runs are about 8–9 runs and 8–9 hours a month,
inside the 25 included hours. When the hours run out, scheduled runs wait for the next month (or more hours can be bought in App
Store Connect); nothing else changes, and the Mac close-out works as before.

## When a run fails at the start

- **"No project found" / the generated project is missing:** check the `ci_post_clone.sh` log (Homebrew or XcodeGen).
- **Build numbers:** since 8 November 2026 `tools/generate-project.sh` uses Xcode Cloud's own `CI_BUILD_NUMBER` there (not the
  commit count). It warns when the number is not above the last upload in `docs/release/builds.md`; before an Xcode Cloud
  archive is uploaded, set the product's next build number above that floor in App Store Connect.
- **Signing errors:** add an environment variable `DEVELOPMENT_TEAM` with the team ID to the workflow
  (`tools/generate-project.sh` passes it to both targets).
- **Simulator not available:** pick another iPhone in the Test action.
