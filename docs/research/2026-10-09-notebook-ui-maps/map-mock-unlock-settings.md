# Map: `unlock-settings-methods.html` (“Back Pages”) → current code

Scope: paywall, locked Home, Settings root and every subpage, walk rhythm, Data and Delete-all, Methods (scorecard, body age, experiment),
About / privacy policy. Read-only survey of branch `claude/gifted-ride-wodtmy` (2026-10-09). Owner answers in `decisions.md` override the
mock wherever they differ; those overrides are marked **[OWNER]**.

Files surveyed:
- Mock: `docs/specs/ui-mocks/unlock-settings-methods.html` (1212 lines; line 574 is the inline SVG sprite, lines 575–689 the static page, 690–1210 the JS that renders nine phones).
- Sources: `docs/specs/ui-mocks/src/store/{template.html, build_store.py, store_marks.py, strokes.py, paths.json}`.
- Code: `App/Paywall/*`, `App/Settings/*`, `App/Methods/*`, `Sources/AppPresentation/{Paywall,Settings,Methods,Data}/*`, `App/Chrome/AccessibilityID.swift`, `UITests/*`, plus the files they touch (`App/Screens/SceneScreenContent.swift`, `App/Root/AppRootView.swift`, `App/Onboarding/TrialStep.swift`, `Sources/AppCore/Settings/MethodsContent.swift`, `Tests/VitalsCoreTests/{UIStringCatalogTests,DynamicTypeSourceGuardTests}.swift`).

---

## 0. Mock provenance (what is the source of truth)

| Item | Finding |
|---|---|
| Published mock vs `src/store/template.html` | **The template is stale.** A diff of `<script>`/CSS/`<main>` shows the published HTML is newer in 9 places: cycle mark is 84×12 with a solid pen bar (template: 56×12 dashed); legend “drawn to a one-hour scale” (template “drawn to one hour”); Methods TOC leader starts after the title’s last word + a visually-hidden “section ” prefix on the number; § 10 adds “Each signal’s hazard ratio (HR)…” under “What each signal is worth”; § 10 “Typical range” caption is “Wider without a VO<sub>2</sub> max calibration” (template: “Shown as numbers, never ‘about’”); paywall merges “What’s included” + “After the trial” into one list with verdicts; Restore moved directly under the price; Delete sheet’s “To keep a copy…” moved under the lead; two extra Methods phones (`p-meth2` at § 9, `p-meth3` at § 22). **Implement from the published HTML, not the template.** |
| `build_store.py` | Not runnable in-repo: it opens `../ui-dirs/notebook.html` (the old name of `field-notebook.html`; no `ui-dirs/` exists). Its `EXT` list (the “How this extends the system” text) is also older than the published text. Only the icon half of the pipeline is reproducible. |
| `store_marks.py` + `strokes.py` → `paths.json` | **Reproducible.** Running `python3 store_marks.py out.json` on copies reproduces `paths.json` exactly (32 icons + 8 extras), and every `<g id="i-*">`/`<g id="x-*">` in the published sprite equals `paths.json`. `store/strokes.py` is byte-identical to `focus/strokes.py`; differs from `home/strokes.py` only by an `if __name__ == '__main__':` guard. |
| Icon single-source conflict | `check` exists in **three different geometries**: `store/` + `onboarding/` (seed 331, `poly(... n=12, bows=[0.2,-0.4])`, w 2.4), `focus/focus_marks.py:209` (different), `dark/strokes.py:277` (different). `bell` is identical in store and focus. All other shared marks (back, moon, person, band, phone, calendar, tag, pause, card) match `onboarding/onb-paths.json`. The icon tool (`tools/notebook-icons/`) must pick one `check`. |
| Example data | Mock’s pencil “example data” label, `10:02` status bar, `$8.99`, `Thu, Oct 9`, `Oct 18/23`, `38/60`, `72%`, `48 ratings`, `3.0.0 (605)`, `Male`, `1985`, `United States` are sample data — none of it goes into the catalog (handoff §2 “样稿里的示例数据不进文案”). |

---

## 1. Owner decisions that change this mock

| # | Mock shows | **[OWNER]** implement instead |
|---|---|---|
| 6 | Locked card (trial ended) has “Unlock for $8.99” that purchases in place, then the card turns into “You’re all set / Unlocked. One-time purchase of $8.99. Not a subscription. / Done”. | Card’s primary button **opens the paywall** (R-P6-8 single purchase path). The card-done state (`homeLocked` `cardDone`) is dropped. Home while locked draws **line art only**, nothing from before (R-P5-B6) — matches the mock’s `noData` sketch. |
| 5 | `--rust #9A3A2A`, “only for destructive actions”. | Rust **only for “Delete all data”** (Data row + Delete sheet). Into the light token set; dark gets a same-hue value with enough contrast (night mock has no `--rust` and no `--edge` — both must be added to dark). WHOOP “Disconnect…” is **not** rust. |
| 4 | Settings › Scene & Focus: “Body age” tick + “Hide age line” tick. | Same two switches (`bodyAgeOptOut`, `hidesAgeLine`); “Hide age line” now means hide/show the age **entry on Home**; tap-figure gesture is gone → footer `settings.sceneFocus.footer` (“With the age line hidden, tapping the figure no longer shows your age…”) is now wrong and must be rewritten. |
| 9 | (Methods TOC section titles) | English says **resistance**, not effort. `MethodsContent.readingTheScene` already says “how much resistance your body has today”. Onboarding key `onboarding.tour.slope.title` changes elsewhere. |
| 10 | Methods § 10 has no calibration copy. | Body age shows an “Early estimate” during calibration → `MethodsContent.uncertainty` paragraph 5 (“until … tapping the figure only shows ‘Calibrating’…”) contradicts it; see §9 risk R3. |
| 1 | — | No tap/double-tap starts focus: Methods `readingTheScene` / `dataSources` copy that describes taps is stale (see R3). |
| 7 | Connections row “WHOOP · Connected ›”. | WHOOP page sign-in uses the ink button, no WHOOP logo; WHOOP-derived readouts carry “Data by WHOOP” (detail sheets, not this mock). |

---

## 2. What the mock adds to the design system (goes in `App/Notebook/`)

From the mock’s nb-store CSS block (lines 316–572) and “How this extends the system” (line 636):

### 2.1 Tokens (light; dark values missing — must be derived per decision 5)
| Token | Value | Use |
|---|---|---|
| `--rust` | `#9A3A2A` (6.4:1 on paper) | “Correction ink”. Delete all data only **[OWNER 5]**. Pressed: `#83301F`. Primary-rust inner ring `rgba(244,245,241,.3)`. |
| `--edge` | `rgba(100,108,126,.8)` (3.6:1) | Printed outline of a control (stepper). |
| reused | `--paper #F4F5F1`, `--sheet #FAFAF7`, `--ink #262C38`, `--ink-2 #525B6C`, `--ink-3 #646C7E`, `--pen #34498A`, `--rule #CDD3DD`, `--margin #E2B396`, `--hatch`, `--wash-band #E2E7F0`, `--wash-clear`, `--wash-cloud`, `--tape`, `--fog` | unchanged from Home |

Pen-wash states used everywhere: hover `rgba(52,73,138,.035)` / `.06`, pressed `.07`; ink hover `rgba(38,44,56,.05)`.

### 2.2 Type roles used on these screens (CSS px → pt; all must be `Font.custom(_:size:relativeTo:)`)
| Role | Font | Size/line | Where |
|---|---|---|---|
| Page title `.p-title` / sheet title `.s-title` | Alegreya Sans 500 | 27/1.12 | “Settings”, “Walk rhythm”, “Data”, “Methods & disclaimer”, “Unlock Longroad”, “Delete all data?” |
| Lead `.p-lead`, `.sheet-body .lead` | Alegreya Sans 400 | 16/1.45, ink-2 | page leads |
| Running head `.backbtn span` | Alegreya Sans SC 500 | 15, tracking .06em, ink-2 | “Home”, “Settings” |
| Section head `.ixh`, `.lab`, `h3.plain` | Alegreya Sans SC 500 | 12.5, tracking .08em, ink-2 | “Longroad Unlock”, “Connections”… |
| Stamp `.stamp` | Reddit Mono 400 | 10.5, ink-3 | “from Health”, “today”, “advanced”, “default 40”, “§ 9” |
| Row label `.k` | Alegreya Sans 400 | 16.5/1.25 | index rows |
| Row value `.v` | Alegreya Sans 400 | 15, ink-2 | “Connected”, “Allowed” |
| Row number `.num` | Reddit Mono **300** | 17, unit `small` Reddit Mono 400 11 ink-2 | “40 + 5 min”, “60 bpm”, “1985”, “3.0.0 (605)” |
| Sub line `.ln-sub`, `.foot`, `.note p`, `.status-line` | Alegreya Sans 400 | 13.5/1.35–1.4, ink-2 | |
| Big price `.big` | Reddit Mono **300** | 54/.86, tracking −.03em; `small` 14 | “$8.99 once” |
| Facts `dd b` | Reddit Mono 400 | 19 | “14 days”, “none” |
| Data row title `.drow b` | Alegreya Sans 500 | 17.5/22, **pen** (rust when danger) | |
| Methods section title `.msec h3` | Alegreya Sans 500 | 20/1.2 | |
| Methods body `.msec p` | Alegreya Sans 400 | 15.5/1.45 | |
| Epigraph | Alegreya Sans italic 400 | 20/1.35 | |
| Contents row `.toc .k` | Alegreya Sans 400 | 15.5/1.3; page number Reddit Mono 12.5 ink-3 | |
| Buttons | primary Alegreya Sans 500 17 (h 50, radius 4, ink fill, inset 3px ink + 1px paper@.26 ring); secondary Alegreya Sans 500 16 pen; act link 500 16 pen; option `.opt` 500 15.5 pen (ink when checked) | |

`DynamicTypeSourceGuardTests` forbids `.custom(` in `App/` (allowance list is empty) — see §8.

### 2.3 New / extended components (named for the plan; all view-layer)
| Component (proposed) | Mock class | Spec |
|---|---|---|
| `NotebookPage` | `.view`, `.view::before` | paper + 15pt grid (offset 7) + apricot double margin rule at x 59–63, opacity .85 (sheets .5). |
| `PageHeader` (running head) | `.phdr`, `.backbtn` | 48pt bar at top; Back icon in the 60pt margin (44×44, icon 24) + small-caps label of the page it returns to; **accessibility label “Back to {label}”**. Big title below in the content column (x 72). |
| `IndexSection` | `.ix/.ixm/.ixc/.ixh/.lns/.foot` | margin icon 24pt centered in 60pt column; small-caps head (+ optional stamp); ruled rows (top rule + bottom rule per row); optional foot sentence. |
| `IndexRow` | `.ln`, `.ln-top`, `.k`, `.ld`, `.v`/`.num`, `.chev`, `.ln-sub` | label (+ stamp) · dotted leader (1.5pt dotted, ink-3@.5, baseline +5) · value · tick box or chevron (16pt ink-3); min height 46; optional sub line (13.5, ink-2, pad-right 24). Variants: static, push (button + chevron), switch (`role=switch`, whole row is the 44pt target), choice (radiogroup with pencil ring), stepper row, actions row (`.acts` of pen links). |
| `TickBox` | `.tick` | printed 22×22 box, 1.25pt ink-3 border, radius 3; checked = `check` icon 29pt in pen overhanging the box (offset −1,−9). |
| `PencilRingChoice` | `.choice/.opt/.ring` | two words; the chosen one in ink inside the `x-ring` stroke (viewBox 96×60, `preserveAspectRatio=none`, pen); the other in pen; changing it **asks first** (Night data sheet). Same ring as the Slope tier scale. |
| `TallyGates` | `gates(total,on)` | the confidence tally run on: groups of five (four 1.5×10 bars at 3.3 pitch + a diagonal strike), group width 17, counted in pen, rest pen@.22. Used for trial day N of 14 and experiment n of 60. |
| `NotebookStepper` | `.stp` | 36pt-high outline (`--edge`, radius 4) holding two 44×44 pen buttons (`minus`/`plus` icons 20pt), divider inset; disabled = ink-3@.45. a11y: group label “{Tier} slope, reading minutes” / “…, walk-break minutes”; buttons “Shorter” / “Longer”; value `aria-live=polite`. |
| `CycleMark` | `markCycle(r,w)` | 84×12; base rule; ink 2pt line = reading minutes, 2pt gap, pen 3.5pt bar = walk minutes, scale 80/60 per minute (one hour = 80). Legend: ink line “Reading”, pen bar “Walk break”, “drawn to a one-hour scale”. |
| `TierGlyph` + ring | `.tbm`, `x-tier-{flat,gentle,uphill,steep}` | 36×22 glyph (viewBox 40×24) in the margin; current tier in ink with pencil ring, others ink-3. Same glyphs as Slope sheet tiers. |
| `ActionEntryRow` (data row) | `.drow` | entry-shaped button: margin icon (pad-top 17), title 17.5 pen, explanation 14 ink-2; ruled; `danger` → title and icon rust. |
| `MarginNote` | `.note`, `.lnote` | margin icon 22pt + 13.5 ink-2 sentence. |
| `NotebookSheet` | `.sheet`, `.sheet-top`, `.sheet-body`, `.sheet-foot` | radius 26 top; header 62pt: grabber (`x-grabber`), margin icon (pen when “done”), small-caps label + stamp, Close X (44pt, “Close”); scrolling body (pad 2/22/72/72, bottom fade mask 64); **footer** (sheet colour, top rule, pad 10/16/30/72) holding buttons. `half` variant height 440 (Night data). |
| Buttons | `.primary`, `.primary.rust`, `.secondary`, `.secondary.rust`, `.act`, `.pill` | see §2.2. Disabled primary opacity .85. |
| `BigFigure` + caption | `.fig/.big/.fig-cap` | price row; same component as the Slope sheet’s “46 ms”. |
| `FactsRow` | `.facts` (dl, 2 columns, ruled) | dt small caps 11.5 ink-2; dd Reddit Mono `b` 19 + unit 12 + one-line span 13. |
| `VerdictList` | `.mlist` | margin icon 22 + sentence 15.5 + small-caps verdict at right (`stops`/`paused` ink-2, `kept` pen). |
| `DoneEntry` | `.done-e` | check icon 26pt pen in the margin, `lab` + stamp, one sentence. Replaces any toast/green. |
| `StatusLine` | `.status-line` | optional stamp (time) + sentence; `role=status`; `b` 500 ink for the headline. |
| `RuledList` + counted head | `h3.plain` + `.plainlist` | small-caps head left, Reddit Mono count right (“4”); ruled rows 15/1.35. |
| `IndexCard` (locked) | `.lcard`, `.lc-h`, `.lc-rule`, `.lc-b`, `.lc-btns`, `.lc-links` | sheet-coloured card, margin 16, hairline + 1/2pt shadow; head row = 22pt icon in a 56pt margin + `lab`+stamp; **apricot double rule** under the head; body: 24pt title, 15.5 sentence, button row (primary + secondary, nowrap), status line, ruled links row (`What’s included`, `Settings`). |
| `SceneSketch` | `.scene.sketch`, `.scene-hit` | taped scene with hill masked to dashes (pattern 7 on / 4 off) at .5 opacity, walker at the start of the road (translate 36,240.6, scale 1.3), no coral dot; full-scene button labelled “What’s included in Longroad” opens the paywall. **Drawing stays in `SceneView`** (handoff: don’t touch SceneRendering) — only the hit target is new. |
| Methods pieces | `.epi`, `.cth`, `.toc`, `.msec`, `.contrib`, `.formula`, `.bars/.bar-row(.base)`, `.xr`, `.disc` | see §6. |

---

## 3. Icons for these screens

From `store/paths.json` (`icons`, 32-unit grid, SCALE 0.8; `extra` for non-icons). **New in this mock** (`NEWSET` in `build_store.py`):
`lock` (heads the locked card; keyhole is the one dot) · `link` (Settings › Connections) · `archive` (Settings › Data) · `export` · `import` · `trash` (Delete all data, inked rust) · `page` (Share diagnostics) · `minus` · `plus` (stepper).
**Shared, re-inked unchanged:** `back` (every page header) · `tag` (Longroad Unlock; trial ledger; Data note) · `calendar`, `pause`, `card` (first-launch trial ledger) · `check` (tick boxes, done states — **see the 3-variant conflict, §0**) · `moon` (Night data; nightly sync) · `person` (Settings › You) · `band` (WHOOP; Journal import) · `phone` (data stays on this iPhone) · `bell` (Notifications).
**Home set reused:** `settings` (Home header), `slope`, `weather-clear`, `weather-cloudy`, `body-age`, `todays-road`, `focus` (Scene & Focus section; Focus chapter), `info` (About section; notes; Disclaimer; “The picture” chapter), `close`, `chevron`.
**Extras:** `grabber`, `ring`, `tier-flat`, `tier-gentle`, `tier-uphill`, `tier-steep`, `hill`, `walker` (the last two are placeholder scene art — not for the app; the app keeps `SceneView`).
**Missing (no mark in any mock) but needed by current behaviour:** a warning mark (today `exclamationmark.triangle` in `CrossSourceNoticeRow`, `HealthSettingsSection` WHOOP step-writes note, `DeleteAllSection` incomplete); `globe` exists only in `onboarding/` (Region sheet).

SF Symbols to retire in this area (all replaced by notebook icons or dropped):
`IncludedFeatureList` moon.stars/sunrise/mountain.2/bell/book → moon/slope/weather-clear/bell/focus (+ phone for the data line) ·
`TrialTermsView` calendar/pause.circle/tag/creditcard → calendar/pause/tag/card · `PaywallContent` checkmark.circle → check ·
`PurchaseSectionContent` checkmark.seal → check · `SettingsScreen` person.crop.circle, externaldrive → person, archive ·
`DeleteAllConfirmationSheet` clock.arrow.circlepath/gearshape/key/doc/heart/person.crop.circle/bag/folder → none (mock uses a plain ruled list) ·
`Disclaimer` info.circle → info · warning triangles (3 files) → needs a decision.

---

## 4. Paywall — `p-pay` (opened over Settings; mode `trial`)

### 4.1 Mock texts (exact)
Sheet head: icon `tag`; label **Longroad Unlock**; stamp — trial mode `trial not started`; unlock mode during a trial `free trial · ends Oct 18`; after the trial `trial ended Oct 9`. Close X (“Close”).

Body:
- Title **Unlock Longroad**
- Lead — trial: **Try every feature free first, then unlock once to keep it going.** / unlock: **Unlock once to keep every feature going.**
- Big figure: **$8.99** + small **once**; caption **One-time purchase. Not a subscription.**
- Link **Restore purchases**, then status line: while checking `[10:02 AM] Checking purchase status`; found nothing **No purchases found.** This Apple Account has no Longroad trial or unlock to restore.
- Trial mode only, facts row: **Free trial** — `14` days — “Starts when you tap Start free trial” | **Payment info** — `none` — “Nothing to enter now, and no automatic charge”
- Head **What’s included** + right stamp `after the trial` (ended: `paused since Oct 9`); list (icon · text · verdict):
  `moon` Nightly data sync · `slope` A fresh analysis every morning · `weather-clear` Hillside and widget updates through the day · `bell` Strain alerts and a weekly summary · `focus` Focus sessions with walk breaks — verdict **stops** (ended: **paused**);
  `phone` Everything is worked out on this iPhone. Your data stays here, and you can export or delete it anytime. — verdict **kept** (pen).

Footer: trial → primary **Start free trial** + secondary **Unlock for $8.99**; unlock → primary **Unlock for $8.99**.

Done state (replaces the body; sheet stamp = time): title **You’re all set**; check entry —
trial: label **Free trial**, stamp `started 10:02 AM`, “Ends Thu, Oct 23. You won’t be charged automatically when it ends.” + small “To keep everything going after Oct 23, unlock once for $8.99 from Settings.”;
unlock: label **Unlocked**, stamp `Thu, Oct 9`, “One-time purchase of $8.99. Not a subscription.”; footer **Done**.
“How this extends” says: “Restore purchases sits right under the price, so all three actions are on screen without scrolling… No toasts, no green.”

### 4.2 Current code
- `App/Paywall/PaywallSheet.swift` (env → `PaywallContent`), `PaywallContent.swift` (NavigationStack + ScrollView; header/`OfferDetails`/actions/`IncludedFeatureList`; toolbar Close unless `offersNotNow`; `.task { model.load() }`; **auto-dismiss on `.done`**; failures via `.alert`), `OfferDetails.swift`, `TrialTermsView.swift` (GroupBox, 4 terms), `IncludedFeatureList.swift`, `PaywallFailure+Copy.swift`.
- Model `Sources/AppPresentation/Paywall/PaywallModel.swift` — phases `loading / ready(offer) / unavailable / working(product?) / awaitingApproval / done`; `offer: PaywallOffer?` (`trial`, `unlock` with `displayPrice`); `startTrial()`, `unlock()`, `restore()`; `failure: PaywallFailure?` (`storeUnavailable`, `purchaseUnverified`, `restoreFoundNothing`, `purchaseFailed`); `offersNotNow` (onboarding only). `PaywallOffer.trialDays` (= `AppCoreConstants.Entitlement.trialLength`/86400). `PaywallEntryPoint` `.onboarding/.locked/.settings/.sceneTap`.

### 4.3 States the mock does not draw (must still exist)
`loading` (“Getting prices from the App Store”, `paywall.loading`), `unavailable` (+ Retry, `paywall.unavailable`, `common.retry`, ID `Paywall.retryButton`), `awaitingApproval` (Ask to Buy, `paywall.awaitingApproval`), `working` (button spinner; no ActionButtonLabel after Chrome is deleted), purchase failures `purchaseUnverified` / `purchaseFailed`, restore `storeUnavailable`. Mock rule “no toasts” → put them in a `StatusLine` (decide whether the purchase-failure alerts also become status lines). Onboarding entry needs **Not now** (`common.notNow`, ID `Paywall.notNowButton`) — the first-launch mock puts it as the footer secondary.

### 4.4 Readouts → source
| Readout | Source | Status |
|---|---|---|
| `$8.99` | `offer.unlock.displayPrice` (App Store) | exists — render the localized string whole in Reddit Mono; do **not** split digits (mock’s `.cm` kerning trick assumes `$8.99`). |
| “once” suffix | new key | new copy |
| `14 days` | `PaywallOffer.trialDays` | exists |
| sheet stamp “ends Oct 18” | `EntitlementState.trialActive(until:)` | exists (via port) |
| “trial ended Oct 9”, “paused since Oct 9” | `EntitlementState.trialExpired(endedAt:)` / `revoked(at:)` = `lockStart` | in AppCore; needs a pure function in AppPresentation exposing the date (e.g. on `LockPresentation`/`PurchaseStatus`) |
| Done “Ends Thu, Oct 23” | `trialActive(until:)` after purchase | exists; **but** `PaywallContent` dismisses on `.done` today — showing a done entry is a behaviour change (decide; `OnboardingFlowTests.finishWithTrial` expects the trial step to advance to `finale`). |
| “started 10:02 AM” | not stored anywhere as such (trial start = until − 14 d) | derive in pure function, or drop the stamp |

### 4.5 Keys (existing → mock)
Existing (Title Case today; mock is sentence case everywhere — every `--replace` below is a value change):
`paywall.title` Unlock Longroad · `paywall.subtitle.trial` / `.unlock` (= mock) · `paywall.unlockOnce %@` “One-time purchase of %@. Not a subscription.” (mock caption drops the price: “One-time purchase. Not a subscription.”) · `paywall.action.startTrial` “Start Free Trial” → “Start free trial” · `paywall.action.unlockFor %@` · `paywall.action.unlock` “Unlock” · `paywall.action.restore` “Restore Purchases” → “Restore purchases” · `paywall.included.title` “What’s Included” → “What’s included” · `paywall.included.{sync,analysis,scene,alerts,focus,data}` (= mock texts) · `paywall.done` “You’re All Set” → “You’re all set” · `paywall.purchase.checking` (= “Checking purchase status”) · `paywall.failure.restoreFoundNothing.{title,message}` (= “No Purchases Found”/mock sentence) · `paywall.terms.{title,length %lld,afterTrial,price %@,noCharge}` (long-form terms; the mock replaces them with facts + verdict list — see risk R1).
New: `paywall.price.once`, `paywall.facts.trial` (“Free trial”), `paywall.facts.trialDays`/“days”, `paywall.facts.trialStarts` (“Starts when you tap Start free trial”), `paywall.facts.payment` (“Payment info”), `paywall.facts.paymentNone` (“none”), `paywall.facts.paymentDetail` (“Nothing to enter now, and no automatic charge”), `paywall.included.afterTrial` (“after the trial”), `paywall.included.pausedSince %@`, verdicts `stops`/`paused`/`kept`, stamps `trial not started` / `free trial · ends %@` / `trial ended %@`, done entries (“Free trial”, “started %@”, “Ends %@. You won’t be charged automatically when it ends.”, “To keep everything going after %@, unlock once for %@ from Settings.”, “Unlocked”).

### 4.6 App Store 3.1.1 (non-subscription app, $0 non-consumable trial) — must survive
Implemented today and guarded by tests/comments (R-P6-8, phase-6 plan §3.5):
1. **Price only from the App Store** (`displayPrice`); no hard-coded price/currency; **no purchase button without a price** (`PaywallOffer` nil → `.unavailable` + Retry; restore still works).
2. **Trial terms visible before the trial button, same screen, above it** — four items: length (`trialDays`), what stops after the trial (source-neutral, R-P6-36; data stays, export/delete), the one-time price after, no payment info + no automatic charge. Tested by `PaywallRestoreTests.testPaywallShowsTermsAboveTrialButton` and `OnboardingFlowTests.testOnboardingTrialTermsAboveTrialButton` (`terms.maxY ≤ trialButton.minY`, trial button within the window, `Paywall.price` exists).
3. **“Not a subscription”** stated with the price (`paywall.unlockOnce`, `paywall.terms.price`).
4. **Restore Purchases in three places**: paywall, locked card, Settings purchase section (`PurchaseStatus.offersRestore`: all but `.unlocked`, including `.pending`).
5. **Trial button only for `trialAvailable`** (`PaywallOffer.init?` gives `trial` only then); locked card’s trial/unlock both route through the paywall (`LockReason.offersTrial`).
6. **No StoreKit `ProductView`/`StoreView`** (bypass `EntitlementService` verification/finish).
7. Ask-to-Buy wording (`awaitingApproval`); unverified transactions don’t unlock (`purchaseUnverified`).
3.1.2 (auto-renewing subscriptions) does not apply — there is no subscription; the “not a subscription / no automatic charge” sentences are what keep the one-time model unambiguous. Don’t add subscription-style renewal copy.

### 4.7 IDs to keep on the new paywall
`Paywall.sheet` (container; audit + tour anchor), `Paywall.trialButton`, `Paywall.unlockButton`, `Paywall.restoreButton`, `Paywall.retryButton`, `Paywall.notNowButton`, `Paywall.terms` (container of the terms — must sit above the trial button), `Paywall.price` (the printed price), `Paywall.includedList` (verdict list).

---

## 5. Locked Home — `p-lock` (trial ended)

### 5.1 Mock texts
Home header as usual (Settings gear, date). Scene: sketch (see `SceneSketch`), whole scene is a button “What’s included in Longroad” → paywall (mode trial if never trialled, else unlock).
Card head: icon `lock`; label **Free trial**; stamp `not started` / `ended Thu, Oct 9`. Apricot double rule.
- trialAvailable: title **Start your free trial**; text “Your hillside, alerts, and focus sessions begin once you start the free trial.”; buttons **Start free trial** (→ paywall trial) + **Restore purchases**.
- trialEnded: title **Your free trial has ended**; text “Nightly data sync and hillside updates are paused. Unlock once to pick up where you left off.”; buttons ~~Unlock for $8.99~~ → **[OWNER 6]** opens paywall (label: keep `paywall.action.unlock` “Unlock” — a price would force a products load on Home) + **Restore purchases**.
- Restore status line under the buttons (same two texts as §4.1).
- Links row: **What’s included** (paywall, scrolled to the list) · **Settings**.
- Under the card, margin note (`phone`): “Your data stays on this iPhone. Export and delete are always available in Settings.” (= `locked.dataNote`).
- Not drawn: **refunded** (`locked.title.refunded` “Purchase Refunded, Access Paused”, `locked.message.refunded`) — needs its own head label/stamp (e.g. “Longroad Unlock · refunded <date>” from `revoked(at:)`).
- Not drawn: entitlement `pending` (R-P6-23: no card, taps no-op).

### 5.2 Current code
`App/Paywall/LockedOverlay.swift` (centered card, glass buttons, `ViewThatFits` + scroll fallback, `.dynamicTypeSize(...ChromeMetrics.sceneChromeDynamicTypeLimit)`, presents `PaywallSheet(.locked)` and `SettingsScreen()` as sheets), `LockReason+Copy.swift` (title/message/primary keys). Placed by `App/Screens/SceneScreenContent.swift` (`if let lockReason { LockedOverlay(... onUnlock: model.requestPaywall(from: .locked), onRestore: model.restorePurchases()) }`, restore failure `.alert`). Model: `SceneScreenModel` (`requestPaywall(from:)`, `paywallEntryPoint`, `restorePurchases()`, `restoreFailure`, locked tap → paywall `.sceneTap`). Logic: `LockPresentation.reason(for:)`, `LockReason.offersTrial`. DEBUG `-DVScreen locked`: `AppRootView` overlays `LockedOverlay(reason: .trialEnded, onUnlock: {}, onRestore: {})` — must be updated with the new card.

### 5.3 Keys
Existing: `locked.title.{trialAvailable,trialEnded,refunded}` (Title Case → sentence case), `locked.message.*` (= mock), `locked.included` “What’s Included” → “What’s included”, `locked.dataNote` (= mock), `common.settings`, `paywall.action.{startTrial,unlock,restore}`.
New: card label “Free trial”, stamps `not started` / `ended %@`, scene-hit a11y label “What’s included in Longroad”, refunded label/stamp.

### 5.4 IDs/tests
`Locked.overlay` (card container; audit anchor; `SmokeTests`, `OnboardingFlowTests` assert absence), `Locked.primaryButton`, `Locked.restoreButton` (`PaywallRestoreTests.testLockedUserRestoresPurchase`: tap → overlay disappears, `Scene.canvas` + `Scene.settingsButton` still exist), `Locked.includedButton`, `Locked.settingsButton` (`DeleteAllDataTests.testLockedUserCanReachDataRights`: opens Settings → Data).
`PaywallRestoreTests.testLockedTapOnSceneOpensPaywall` taps `Scene.canvas` at normalized (0.5, 0.2) and expects `Paywall.sheet` — in the mock layout the scene spans y 104–374 of 844 (0.12–0.44), so 0.2 still lands on the sketch, but the hit must be on/inside the element identified `Scene.canvas` and must not be covered by the header.

---

## 6. Settings — `p-set` (trial active), `p-rhy`, `p-data`, `p-del`

### 6.0 Navigation
Mock: Settings is a **pushed page** (running head “Home”, back slides the page) and subpages push with running head “Settings”. Current: `SettingsScreen` is a **sheet** with a `NavigationStack`, “Done” (`Settings.doneButton`) in the toolbar; opened from `SceneScreenContent` (`showsSettings`, optional `SettingsRoute` for chrome-line capsules) and from `LockedOverlay`. Changing sheet → push touches Home (`SceneScreenContent`, `AppRootView`) and the deep link handler (`AppLink.scene` closes settings). `SettingsRoute` (`whoop, profile, hardwareChanges, rhythm, alertLayers, data, methods, methodsTopic(MethodsTopic), privacyPolicy, debug`) and `initialPath(for: DebugLaunchScreen)` keep working either way. Decide; the tour/tests only need the IDs.

Page: running head **Home**; title **Settings**; sections in this order (= `SettingsSection.allCases`: purchase, connections, you, sceneFocus, notifications, data, about — same as mock; R-P6-9 all sections in every entitlement state).

### 6.1 Longroad Unlock (icon `tag`)
| State (`PurchaseStatus`) | Mock row(s) |
|---|---|
| `.trial(endsAt)` | **Free trial** ··· `ends Oct 18`; sub: tally gates (14, day N) + `day 6 of 14`; actions: **Unlock for $8.99** (→ paywall, mode unlock) · **Restore purchases** + status line |
| `.locked(.trialEnded)` | **Free trial** ··· `ended Oct 9`; sub “Nightly sync and hillside updates are paused.”; actions **Unlock for $8.99** · **Restore purchases** |
| `.locked(.trialAvailable)` | **Free trial** ··· `14 days` (mono); sub “Not started. No payment info needed.”; actions **Start free trial** · **Restore purchases** |
| `.unlocked` | **Unlocked** ··· ✓(pen) `one-time purchase` |
| `.locked(.refunded)`, `.pending` | not drawn — `paywall.purchase.checking` “Checking purchase status” exists for pending; refunded uses `locked.title.refunded` |
Foot: “Export, import, and delete keep working whether or not Longroad is unlocked.” (= `paywall.purchase.footer`).
Current: `App/Paywall/PurchaseSection.swift` → `PurchaseSectionContent.swift` (Form `Section`, `LabeledContent` “Free Trial Ends”, glass-free buttons, restore spinner, failure `.alert`). Model `PurchaseStatus` (`offersPurchase`, `offersRestore`), `PaywallModel(entryPoint: .settings)` used **only for restore — it never loads products**, so “Unlock for **$8.99**” has no price today; either keep “Unlock” or load products here (new App Store call on every Settings open). Keys: `paywall.purchase.{header,trialEnds,unlocked,checking,footer}`.
Readout gaps: **day N of 14** and **ended <date>** need a pure function (from `trialActive(until:)` − `AppCoreConstants.Entitlement.trialLength`, and `lockStart`); new keys “ends %@”, “day %lld of %lld”, “Not started. No payment info needed.”, “Nightly sync and hillside updates are paused.”, “one-time purchase”.
IDs: `Paywall.purchaseSection` (status row; tour stop `settings-purchase` via `-DVScreen purchase`, scenario `.fresh`), `Paywall.unlockButton` (also used for the Settings “Unlock”/“Start free trial” link — **same ID as the paywall’s unlock button**), `Paywall.restoreButton` (same ID reused).

### 6.2 Connections (icon `link`)
Rows: **Night data** ··· pencil-ring choice `WHOOP` / `Apple Watch` (radiogroup); **WHOOP** ··· `Connected` ›; **Apple Health** › (no leader) with sub “Reads heart rate, steps, workouts, sleep, and your birth date and sex”.
Foot: “Night data is where your sleep and overnight readings come from. Switching sources starts your baselines over.” (= `settings.nightData.footer`, casing).
Night data switch sheet (half sheet, 440): head icon `moon`, label **Night data**, stamp `now WHOOP`; title **Switch night data source?**; body = `settings.nightData.confirm.messageAppleWatch` / `…messageWhoop` (mock’s WHOOP text omits “If WHOOP isn’t connected yet, connect it on the WHOOP page.” — keep the current sentence); footer **Switch to Apple Watch** / **Switch to WHOOP** + **Cancel**.
Current: `SettingsScreen.connections` (Section: `NightSourceRow` [Picker + `.confirmationDialog`], `CrossSourceNoticeRow` when `CrossSourceNotice.shows`, NavigationLink → `.whoop` with `WhoopSettingsPage.statusKey`), then `HealthSettingsSection` (embeds onboarding `HealthAccessView`, “Check Access in Health” link, WHOOP step-writes warning, header “Apple Health” + footer). Models: `NightSourceChoiceModel` (`current`, `choose`, `confirm`, `cancel`, `pendingChoice`, `isConfirming`), `WhoopConnectionModel`, `WhoopDisconnectModel`, `HealthAccessModel`, `CrossSourceNotice.shows`, `environment.hasWhoopStepWrites`.
Not in the mock but must be kept: **cross-source notice** (`settings.crossSource.{title,body}` + Learn more → `.methodsTopic(.dataSources)`); the **WHOOP page** (`WhoopSettingsPage`: status, `WhoopConnectView` from onboarding — sign-in button per **[OWNER 7]**, Disconnect… → `WhoopDisconnectDialog` two destructive options, results, footers incl. `settings.whoop.appleWatchSourceNote`); the **Apple Health page** (mock’s chevron implies a subpage holding today’s `HealthSettingsSection` content). WHOOP disconnect stays a system dialog or a notebook sheet — it is destructive but **not rust** [OWNER 5].
Keys: `settings.connections.header`, `settings.nightData.{title,whoop,appleWatch,footer,confirm.*}`, `settings.whoop.*` (status values `Connected`, `Not Connected`, `Not Connected (Credentials Saved)`, `Reconnect Needed`), `settings.health.*`, `settings.crossSource.*`. New: Apple Health row sub, `now %@` stamp.
IDs: `Settings.nightSource`, `Settings.whoopPage` (tour taps it), `Settings.whoopScreen`, `Settings.disconnectButton`, `Settings.healthSection` (on the “Check access in Health” link), `Settings.crossSourceNotice`.

### 6.3 You (icon `person`)
Mock (inline on the root, no separate “You” page): **Sex** `from Health` ··· `Male`; **Birth year** `from Health` ··· `1985` (mono); **Region** ··· `United States` ›; **Regular training** [tick]; **VO<sub>2</sub> max calibration** ··· `not calibrated` ›; **Sleeping RHR reference** ··· `60 bpm` › with sub “The sleeping heart rate your body age compares against. Default for men.”. Foot: “Sex and birth year come from the Health app. To change them, edit your details in Health.”
Current: `SettingsScreen` `.you` → NavigationLink (`Settings.profilePage`) → `ProfileSettingsPage` (`Settings.profileScreen`): `ProfileFactsView` (sex, birth year, **cycle** when `showsCycle`), “Read Again from Health”, “Add Details in Health” link when missing, Regular Training toggle, `RegionPicker` (menu; shared with onboarding), `VO2CalibrationRow` (TextField + Save + offset + messages), `SleepRHRReferenceRow` (TextField + Save + messages), link to `HardwareChangesPage` (`Settings.hardwareChanges` → `Settings.hardwareChangesScreen`: DatePicker, “Record This Day”, list with swipe-delete).
Gaps vs mock: Cycle row, Read again / Add details, VO2 offset + messages, RHR messages, and **WHOOP Device Changes** are not drawn — keep them (VO2/RHR/Region become pushed pages or sheets per the chevrons; Region can reuse the first-launch `regionSheet` design: `globe` icon, label “Region”, stamp “life tables & holidays”, radio list, fine print “Used for the life table and public holidays.”).
Readouts: sex/birth year `ProfileFactsDisplay` (`notRead`/`missing`/`value`); Region = `ProfileSettingsModel.region` ?? `deviceDefaultRegion(locale:)` → localized name; VO2 value `profileSettings.vo2MaxCalibration` (nil → “not calibrated”); RHR value = override ?? sex default (`AgeParameters.Metric.SleepRHR.referenceMale/Female`, 60/64), sub “Default for men./women.” → small pure function.
Keys: `settings.you.title`, `settings.profile.*`, `settings.region.*`, `settings.vo2.*`, `settings.rhr.*`, `settings.hardwareChanges.*`, `settings.save`. New: `from Health` stamp, `not calibrated` (exists as `settings.vo2.placeholder` “Not Calibrated”), RHR sub sentences, You foot (shorter than `settings.profile.health.footer`).
IDs: `Settings.profilePage` and `Settings.profileScreen` are **tour anchors** (`settings-profile` stop taps `profilePage` and waits for `profileScreen`) — flattening “You” into the root breaks that stop; keep a profile page (e.g. for the detail rows) or move the IDs and update `ScreenshotTour`. `Settings.profileFacts`, `Settings.regionPicker`, `Settings.hardwareChanges`, `Settings.hardwareChangesScreen` (tour stop via `-DVScreen hardwareChanges` → `initialPath [.profile, .hardwareChanges]`).

### 6.4 Scene & Focus (icon `focus`)
Mock rows: **Body age** [tick]; **Hide age line** [tick] (only while Body age is on); **Rate focus sessions** [tick]; **Personal experiment** [tick] with sub — on: “Still watching (38/60). Reading blocks and walk breaks vary a little so Longroad can learn what suits you.” / off: “Off. Focus follows your walk rhythm.”; **Walk rhythm** `today` ··· `40 + 5 min` ›.
Foot: “Rating your focus sessions is how the energy forecast and your personal experiment learn what works for you.”
Current: `App/Settings/SceneFocusSection.swift` — three `Section`s: Body Age toggle (`Settings.bodyAgeToggle`) + footer `settings.sceneFocus.bodyAge.footer`; Hide Age Line (if `showsBodyAge`), Rate Focus Sessions (`Settings.sceneFocus` ID on this always-present row), Walk Rhythm link (`Settings.rhythmTable`) + footer `settings.sceneFocus.footer` (**stale per [OWNER 4]**); Personal Experiment toggle (`Settings.experimentToggle`) + `FootnoteText("settings.experiment.footer", learnMore: → .methodsTopic(.experimentPower))`. Model `SceneFocusSettingsModel` (`showsBodyAge`, `hidesAgeLine`, `selfRatingEnabled`, `experimentEnabled`).
Readout gaps: “(38/60)” needs `ExperimentStatusPort.experimentStatus()` in Settings (two factors can have different n — needs a pure “summary n” rule or show per-factor); “today” + “40 + 5 min” needs today’s slope tier from `ScenePort.latestSceneSnapshot()?.base.slopeTier` → `RhythmTableModel.rhythm(for:)` (pure mapping SlopeTier ↔ StatusTier), absent when no snapshot / locked. The body-age footer and the experiment Learn more are not in the mock — decide whether to keep them (body-age footer explains what opt-out does; R-P6-21 transparency relies on the experiment footer + Methods link).
Keys: `settings.sceneFocus.{header,bodyAge,bodyAge.footer,hideAgeLine,selfRating,footer}`, `settings.experiment.{title,footer}`, `settings.rhythm.title`. New: experiment sub sentences, `today` stamp, “%lld + %lld min”.

### 6.5 Walk rhythm page — `p-rhy`
Running head **Settings**; title **Walk rhythm**; lead “How long you read before getting up, and how long you walk. The steeper the slope, the shorter the reading and the longer the walk.”; legend (ink line) **Reading** · (pen bar) **Walk break** · “drawn to a one-hour scale”.
Four blocks, flat → steep (`RhythmTableModel.tiers = [.go, .steady, .care, .recover]`): margin tier glyph (ring on today’s); head `Flat · Go`, `Gentle · Steady`, `Uphill · Care`, `Steep · Recover` + stamp `today` + cycle mark; rows **Reading** [stamp `default 50` when changed] ··· `50 min` [− +]; **Walk break** [stamp `default 5`] ··· `5 min` [− +]; when changed: **Restore default**.
Defaults/ranges (match the mock exactly): `FocusConstants` go 50+5, steady 40+5, care 30+10, recover 25+10; `AppCoreConstants.Settings.readingMinutesRange` 10…90 step 5, `walkingMinutesRange` 1…30.
Note (`info`): “If you change a slope’s times, focus on those days uses your times and isn’t part of the personal experiment.”
Current: `App/Settings/RhythmSettingsScreen.swift` (Form; section header = `SceneVocabulary.slopeWord(...)` → “Flat”, “**Gentle slope**”, “Uphill”, “Steep”; system `Stepper`s; “Restore Default”; footer `settings.rhythm.footer`). Model `RhythmTableModel` (`rhythm(for:)`, `isOverridden`, `setReadingMinutes`, `setWalkingMinutes`, `resetToDefault`, ranges).
Gaps: tier verbs Go/Steady/Care/Recover have no user-facing copy anywhere (only in replay/inspect code) — shared with the Home Slope entry (“Gentle slope · Steady”), so define them once (Home step). “default N” stamp needs the default rhythm per tier (`FocusConstants.Rhythm.*` via `RhythmOverrides`) exposed by the model (pure). Today ring needs ScenePort (as §6.4).
Keys: `settings.rhythm.{title,reading,walking,reset,minutes %lld,footer}` (footer splits into lead + note). New: legend texts, “default %lld”, stepper a11y “Shorter”/“Longer”, group label “%@ slope, reading minutes” / “walk-break minutes”.
IDs: `Settings.rhythmTable` (row), `Settings.rhythmScreen` (page; tour `settings-rhythm`).

### 6.6 Notifications (icon `bell`)
Mock rows: **Permission** ··· `Allowed`; **Strain alerts** [tick]; **Alert layers** `advanced` ··· `3 of 3 on` ›. Foot: “Strain alerts are rare. If you turn them off, the Sunday summary and the walk reminders during focus still come.”
Current: `NotificationSettingsSection` (`NotificationPermissionRow` → `NotificationPermissionControls`: status `Allowed/Off/Not Set Up/Checking…` + action button `Allow Notifications` / `Turn On in Settings`; re-reads on foreground), Strain Alerts toggle (`Settings.strainAlertsToggle`), Alert Layers link (`Settings.alertLayers`), footer `settings.notifications.footer` (+ `whoopNote` when `mentionsWhoopAlerts`). `AlertLayersPage` (`Settings.alertLayersScreen`; three toggles with detail lines; footer + `whoopResetNote`) — **no mock**; draw as an index page of three tick rows with subs. Model `NotificationSettingsModel` (`permission`, `action`, `strainAlertsOn`, `readiness`, `isLayerOn`, `setLayer`, `mentionsWhoopAlerts`).
Readout: “3 of 3 on” = `readiness.count` of `NotificationLayer.allCases.count` (trivial; pure helper). Keys: `settings.notifications.*`, `settings.alertLayers.*` (title “Alert Layers (Advanced)” → row “Alert layers” + stamp “advanced”). New: “%lld of %lld on”, shorter footer. IDs: `Settings.notificationPermission`, `Settings.strainAlertsToggle`, `Settings.alertLayers`, `Settings.alertLayersScreen` (tour via `-DVScreen alertLayers`).

### 6.7 Data row on the root (icon `archive`)
**Your data** ··· `on this iPhone` › with sub “Encrypted backup, WHOOP Journal, diagnostics, delete all data”. Current: Section with NavigationLink `Label("settings.data.title", systemImage: "externaldrive")`, ID `Settings.dataPage` (used by `DeleteAllDataTests.openDataPage` and the tour). New keys: “Your data”, “on this iPhone”, sub.

### 6.8 Data page — `p-data`
Running head **Settings**; title **Data**; lead “Longroad keeps everything on this iPhone. It isn’t included in iCloud Backup.”
Entry rows (`ActionEntryRow`):
- `export` **Export encrypted backup** — “The only way to move your data to a new iPhone: export it here, then import it on the new one.”
- `import` **Import backup** — “Brings in a backup made by Longroad. You’ll need its passphrase.”
- `band` **Import WHOOP Journal** — “From journal_entries.csv in your WHOOP data export. Only a few questions, such as alcohol, late caffeine and travel.”
- `page` **Share diagnostics** — “You see the full report first. It has no health values, WHOOP IDs or tokens.”
- `trash` (rust) **Delete all data** — “Removes everything Longroad stored on this iPhone. You see what’s deleted and what isn’t first.”
Note (`tag`): “Export, import, and delete keep working whether or not Longroad is unlocked.”
Current: `App/Settings/DataPage.swift` (Form: backup section [export button → `PassphraseSheet(.export)`, `ShareLink` “Share Backup File” + ready note when `exportedFile`, import → `fileImporter` → `PassphraseSheet(.importBackup)`, unreadable-file note, `ImportReportText`], journal section [import → fileImporter, progress, `JournalImportOutcomeText`], diagnostics section [→ `DiagnosticsSheet`], `DeleteAllSection` [button + incomplete note]; one `fileImporter` shared via `FileImportKind`; DEBUG auto-opens diagnostics). Models `BackupModel`, `JournalImportModel`, `DiagnosticsModel`, `DeleteAllModel` (phases `idle/confirming/deleting/done/incomplete`).
Not in the mock (must be designed in-system; suggested: `StatusLine` under the relevant row): export ready + **Share backup file**, import report counts, journal counts/skips/failures, unreadable file, “Not everything could be deleted…” (`settings.data.deleteAll.incomplete`), working spinners. `PassphraseSheet` and `DiagnosticsSheet` have no mock → `NotebookSheet` with footer buttons.
Keys (existing, all keep their meaning): `settings.data.{title,export.*,import.*,journal.*,diagnostics.*,passphrase.*,fileOpenFailed,failure.*,deleteAll.*,backup.*}`. Mock row explanations are **new, shorter copies** of `settings.data.backup.footer`, `settings.data.journal.footer`, `settings.data.diagnostics.footer`, `settings.data.deleteAll.footer` — replace, don’t keep both. New lead key.
IDs: `Settings.dataScreen`, `Settings.exportButton`, `Settings.exportShare`, `Settings.importBackupButton`, `Settings.importJournalButton`, `Settings.diagnosticsButton`, `Settings.diagnosticsPreview`, `Settings.diagnosticsShare`, `Settings.diagnosticsClose`, `Settings.deleteAllButton`. `DeleteAllDataTests` requires all five buttons **exist and are enabled while locked** (R-P6-9) via `AppLaunch.reveal` (scroll-to).

### 6.9 Delete all data sheet — `p-del`
Head: icon `trash`, label **Data**, stamp `this iPhone`, Close X. Title **Delete all data?**; lead “This removes everything Longroad stored on this iPhone and returns the app to how it was when you first opened it. It can’t be undone.”; warn (ink, 15) “To keep a copy, cancel and export an encrypted backup first.”
**Deleted** `4`: Your history, scenes, focus sessions and personal experiment records · Your settings and profile choices · WHOOP credentials, if you connected WHOOP · Backup files still inside Longroad on this iPhone.
**Not affected** `4`: Data in Apple Health · Your WHOOP account and its data, if you have one · Backups you saved to Files or another device · Your App Store purchase, which you can restore.
Footer: rust primary **Delete everything** + secondary **Cancel**; while deleting: rust primary disabled **Deleting…** (`aria-live`).
All texts already exist (= `settings.data.deleteAll.{title→“Delete all data?”,lead,exportFirst,removes.*,keeps.*,confirm “Delete Everything”,deleting}`; headers “Deleted”/“Not Affected”). Counts = list length (no data).
Current: `DeleteAllConfirmationSheet.swift` (Form + `safeAreaInset` bottom bar with red `.borderedProminent` confirm; toolbar Cancel; `.interactiveDismissDisabled` while deleting). Presented by `DataPage.deleteConfirmationPresented` (phase `confirming || deleting`; dismiss → `cancel()`).
IDs: `Settings.deleteAllConfirm` (rust primary), `Settings.deleteAllCancel` (footer Cancel — the mock also has a header X; disable both while deleting). `DeleteAllDataTests`: cancel → sheet gone, still on Data; confirm → `Onboarding.screen` + `Onboarding.step("tour")` appear, `Scene.canvas` and `Settings.screen` disappear.

### 6.10 About (icon `info`)
Rows: **Methods & disclaimer** › (no leader); **Language** ··· `English` ›; **Privacy policy** › (no leader); **Version** ··· `3.0.0 (605)` (mono). DEBUG: the existing “Debug (Development Builds)” row (verbatim, DEBUG only) stays.
Current: `AboutSection.swift` (NavigationLinks `Settings.methodsLink`, `LanguageRow` [`Settings.languageRow`, opens app’s system settings, value `AppLanguage.current.nativeName`], `Settings.privacyPolicy`, version `AppVersionText.display` [`Settings.version`]; footer `settings.about.languageFooter` — not in mock; keep as foot).
Privacy policy page: **no mock**. Current `PrivacyPolicyPage.swift` (List of `PrivacyPolicyContent.sections` [12: The Short Version … Changes to This Policy], `lastUpdated`, `Disclaimer`, optional “Open on the Web”). Suggest the Methods `msec` layout without numbers. IDs `Settings.privacyPolicyScreen` (tour).
Keys: `settings.about.{header,methods,language,privacyPolicy,version,languageFooter}`, `settings.privacy.{title,openWeb}`.

---

## 7. Methods & disclaimer — `p-meth`, `p-meth2` (§ 9, § 10), `p-meth3` (§ 22)

### 7.1 Page
Running head **Settings**; epigraph (italic 20): “The road ahead is long and winding; I will keep searching, high and low.” — “— Qu Yuan, Li Sao” (= `MethodsContent.epigraph` / `.epigraphSource`); title **Methods & disclaimer**; lead “How the app reads your data, where each number comes from, and what it can’t tell you.” (= `methods.intro`); small-caps **Contents**; contents grouped by Home entry (margin icon + chapter head), each row = title, dotted leader from the last word, `§` number (visually-hidden “section ”), tapping scrolls and focuses the section title.

| Chapter (icon) | § | Title | Current source |
|---|---|---|---|
| The picture (`info`) | 1 | How to read the scene | `MethodsTopic.readingTheScene` |
| | 2 | Where the numbers come from | `.dataSources` |
| | 3 | Moving to a new phone takes a manual import | `.deviceMigration` |
| Slope (`slope`) | 4 | Everyday reasons behind short-term alerts | `.acuteBenignCauses` |
| | 5 | The cost of relabeling a “short-lived disturbance” | `.transientImmuneCost` |
| | 6 | Alcohol isn’t recorded | `.alcohol` |
| | 7 | Sleep midpoint for night-shift workers | `.nightShift` |
| Weather (`weather-cloudy`) | 8 | The energy forecast is a population model | `.forecastModel` |
| | 9 | How your forecast has done | `MethodsModel.Item.forecastScorecard` (`methods.forecastScorecard.title`) |
| Body age (`body-age`) | 10 | **How body age is figured** | **none — new** |
| | 11 | Where each coefficient comes from | `.coefficients` |
| | 12 | Shrinkage factor s(age) | `.shrinkage` |
| | 13 | Retention ratios and overlapping measures | `.retentionAndOverlap` |
| | 14 | Reference population | `.referencePopulation` |
| | 15 | Uncertainty | `.uncertainty` |
| | 16 | Without a VO<sub>2</sub> max calibration, the range is wider | `.vo2Calibration` |
| | 17 | Sleep regularity is slightly overestimated | `.sleepRegularityApproximation` |
| Today’s road (`todays-road`) | 18 | Remaining life expectancy and life tables | `.remainingLifeExpectancy` |
| | 19 | Six limits of microlives, in plain language | `.microlifeLimits` |
| | 20 | Posture lags behind | `.activityRecognitionLag` |
| Focus (`focus`) | 21 | What a personal experiment can show | `.experimentPower` |
| | 22 | Your experiment | `MethodsModel.Item.experiment` (`methods.experiment.title`) |

All 19 existing titles match `MethodsContent` exactly. Order differs from `MethodsContent.sections` / `MethodsModel.items(for:)` (current: content order with experiment after `experimentPower` and scorecard after `forecastModel`) → needs a pure chapter mapping in AppPresentation (e.g. `MethodsChapter` + `MethodsModel.chapters`) and the existing items tests updated. Chapter names reuse the Home entry labels (“Slope”, “Weather”, “Body age”, “Today’s road”, “Focus”) + new “The picture”.
Section layout: margin icon of its chapter; `lab` chapter + stamp `§ n`; h3 title; paragraphs (body), small text ink-2. Mock draws § 1–8 and § 11–21 as placeholder stubs “text from MethodsContent, same layout” → render `MethodsContent` paragraphs.
Disclaimer section at the end: margin `info`, label **Disclaimer**, text “For general wellness only. Not a medical device. Talk with your doctor about medical decisions.” (= `MethodsContent.disclaimer`; new label key).

### 7.2 § 9 How your forecast has done (scorecard)
Bars (Weather sheet bars + second baseline): **This forecast** 72% (pen fill) · **Repeat last rating** 58% (hatched) · **Always “cloudy”** 51% (hatched).
P: “Over your last 48 ratings, the weather matched how you felt 72% of the time. For comparison, always saying cloudy matched 51%, and repeating your previous rating matched 58%.” (= `ForecastScorecardCopy.summary`)
Verdict (500): “So far the forecast does better than both simple rules.” (= `.better`; alternatives `.notClearlyBetter`, `.notBetter`).
Small: “Scored every 4 weeks, last on Mon, Oct 6, with each rating checked against the settings in use at the time. If the forecast stops beating these rules, this page says so.” — **new copy**; facts are true: `SceneConstants.Forecast.Calibration.intervalWeeks = 4`, `ForecastScorecard.evaluatedAt`, out-of-sample parameters per label (doc comment of `ForecastScorecard`).
No-scorecard state (not drawn): `ForecastScorecardCopy.notEnough` “The forecast gets a score once there are {N} ratings to check it against.” — no bars.
Gap: `MethodsModel` exposes only `forecastLines: [String]?`; bars need `ForecastScorecard.{forecast,alwaysCloudy,persistence}.rate` and `evaluatedAt` → add a model field (port already returns `ForecastScorecard?`). New keys: three bar labels, the small sentence.

### 7.3 § 10 How body age is figured (new section)
P1 “Four slow signals are each compared with typical people your age and sex: cardio fitness, sleeping heart rate, sleep regularity and, from age 50, walking speed. Better than typical counts as younger, worse as older.”
P2 “Overlap between signals is discounted, the total shrinks a little as you get older, and it never goes past 10 years either way. It updates once a week, on Mondays.”
h4 **What each signal is worth**; small “Each signal’s hazard ratio (HR) for all-cause mortality, turned into years.”
Table: Cardio fitness / per +1 MET of VO<sub>2</sub> max / −1.5 yrs / HR 0.87 · Sleeping heart rate / per +10 bpm / +1.3 yrs / HR 1.12 · Sleep regularity / per +10 points / −1.5 yrs / HR 0.87 · Walking speed / per +0.1 m/s, from 50 / −1.4 yrs / HR 0.88.
Formula: `Δ = s(age) × Σ r·w·ln(HR) / b` / “b = 0.09 per year · r, w = overlap and weight · capped at ±10 yrs”.
Facts: **Shrinks with age** `1.0–0.7` “1.0 under 45, 0.7 from 65” | **Typical range** `±2–3` yrs “Wider without a VO<sub>2</sub> max calibration”.
Status: no `MethodsTopic` for it; numbers live in `AgeParameters` (`VO2Max.hazardRatioPerMET 0.87`, `SleepRHR.hazardRatioPer10bpm 1.12`, walking 0.88) and in `MethodsContent` prose (`dataSources` ¶4 has the formula; `coefficients`; `uncertainty` ¶1 has “a typical width is ±2–3 years”). **The SRI row is stale**: AgeEngine 3.4.0 (R-P7-8) replaced “+10 points → HR 0.87” with quintile knots (`AgeParameters.Metric.SleepRegularity.knots`); `MethodsContent.coefficients` ¶ still says the linear version too. Needs owner decision (see R3).

### 7.4 § 22 Your experiment (four states)
P: “Each factor is randomized on its own. “Helps” means the more active option, a longer walk break or a shorter reading block, got better ratings for the block that followed.” (= `ExperimentCopy` running summary).
Rows (`.xr`): **Walk break length** / “5 or 10 minutes” / **Still watching** `(38/60)` + gates(60, 38); **Reading block length** / “25 or 50 minutes” / same.
Small: “Latest weekly look: Mon, Oct 6. Nothing is called before 60 qualifying reading blocks on at least 56 days, and nothing appears on the picture.”
Current: `App/Methods/ExperimentStatusSection.swift` (summary lines, `methods.experiment.analyzedAt` date, per factor: name, `ExperimentCopy.status`, notes, settled/back-to-table dates), model `ExperimentDisplay` / `ExperimentFactorDisplay.Status`: `observing(n:needed:reason:)`, `helps`, `noDifferenceOrHarm` (“Possibly the opposite”), `probablyNoDifference`, `settled(FactorMode, since:)` (“Settled: {option}”), `backToTable(since:)`; availability summaries (off, no weekly look yet, unreadable); `recentlyWeakening` note. Only the `observing` state is drawn; the other states reuse `.xr-st` text (status word) without gates, plus notes/dates as small text.
Gaps: “5 or 10 minutes” / “25 or 50 minutes” — new copy from `ExperimentConstants.walkMinutes (5,10)` / `.readingMinutes (50,25)` (`ExperimentFactor.minutes(high:)`); the status word and “(n/needed)” are one backend sentence today (`ExperimentCopy.observing` “Still watching ({n}/{needed})”) — styling them apart needs the parts (n, needed are in `Status`); the small sentence is new copy with `ExperimentConstants.Analysis.displayThreshold 60` and `.minimumClaimDays 56`.
IDs: `Methods.screen`, `Methods.experimentStatus` (tour `experiment` via `-DVScreen experiment` scrolls there), `Methods.disclaimer`. Jump targets: `MethodsScreen(jumpTo: MethodsTopic.rawValue)` from Settings Learn more (`.experimentPower`, `.dataSources`).
Current files: `MethodsScreen.swift`, `MethodsPage.swift` (List + ScrollViewReader; header, contents, items, disclaimer; Reduce Motion aware jump), `MethodsSectionHeader.swift`, `Disclaimer.swift` (also used by onboarding `FinaleStep` and `PrivacyPolicyPage`), `ExperimentStatusSection.swift`. Model `Sources/AppPresentation/Methods/MethodsModel.swift`.

---

## 8. Tests, guards and tour that constrain the rebuild

| Test / guard | Constraint |
|---|---|
| `UITests/PaywallRestoreTests.swift` | 3 tests: locked restore makes `Locked.overlay` disappear; locked tap at canvas (0.5, 0.2) opens `Paywall.sheet` + `Paywall.restoreButton`; `-DVScreen paywall` (`.fresh`): `Paywall.terms` above `Paywall.trialButton`, trial button inside the window and hittable, `Paywall.price` exists. |
| `UITests/OnboardingFlowTests.swift` | trial step: same terms/price/trial geometry + `Onboarding.notNowButton`; trial purchase → `finale` (relies on `phase == .done` advancing, not on a done screen); after onboarding no `Locked.overlay`. |
| `UITests/DeleteAllDataTests.swift` | Settings → `Settings.dataPage` → five buttons; cancel/confirm flow (above); locked path via `Locked.settingsButton`; `Settings.diagnosticsPreview`/`diagnosticsClose`. |
| `UITests/SmokeTests.swift` | `Locked.overlay` checks. |
| `UITests/AccessibilityAuditTests.swift` | `testLocked` (anchor `Locked.overlay`), `testPaywall` (`Paywall.sheet`), `testSettings` (`Settings.screen`), `testMethods` (`Methods.screen`); English + double-length pseudo-language clipping pass; exemptions only for placeholder art, unmeasurable bottom band, disabled controls, and pixel-verified text contrast (the old locked card was the reason for that last one). Handoff: no new exemptions. |
| `UITests/Support/ScreenshotTour.swift` | stops `paywall`, `locked`, `settings`, `settings-purchase` (`Paywall.purchaseSection`), `settings-whoop` (tap `whoopPage` → `whoopScreen`), `settings-profile` (tap `profilePage` → `profileScreen`), `settings-hardwareChanges`, `settings-rhythm` (tap `rhythmTable` → `rhythmScreen`), `settings-alertLayers`, `settings-data` (tap `dataPage` → `dataScreen`), `settings-diagnostics`, `settings-privacyPolicy` (tap `privacyPolicy` → `privacyPolicyScreen`), `methods`, `experiment`. `tapRoot` defaults to `Settings.screen`. |
| `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift` | `.custom(` and `.system(size:` are **forbidden in `App/`** (empty allowances); `dynamicTypeSize(...` allowed only in `SceneScreenContent.swift` and `App/Paywall/LockedOverlay.swift`; `allowancesAreLive` fails if an allowed file stops using the pattern. → the foundation must add an allowance for the notebook typography file (reason: `Font.custom(_:size:relativeTo:)` scales with Dynamic Type) and the locked-card file must move/remove the `LockedOverlay` allowance in the same commit. |
| `Tests/VitalsCoreTests/UIStringCatalogTests.swift` | keys are recognised only inside `localizedInitializers` (`Text(`, `Button(`, `Label(`, `Toggle(`, `Section(`, `LabeledContent(`, `NavigationLink(`, `Link(`, …, `FootnoteText(`). New notebook components that take a `LocalizedStringKey` literal (e.g. `IndexRow("…")`, `ActionEntryRow("…")`, `NotebookButton("…")`) must be added; `FootnoteText(` removed when it is deleted. No CJK literals in `App/`/`AppPresentation`; no dead keys. `tools/ui-strings-legacy.txt` **must not be recreated** (strings.py `check` and the test reject it) — the handoff’s “收口时为空” is moot. |
| `App/Debug` + `AppRootView` | `-DVScreen paywall/locked/settings/purchase/hardwareChanges/alertLayers/diagnostics/methods/experiment` direct launches; `locked` builds `LockedOverlay` by name. |

AccessibilityID inventory for this area (values must not change): `Paywall.{includedList, notNowButton, price, purchaseSection, restoreButton, retryButton, sheet, terms, trialButton, unlockButton}`; `Locked.{includedButton, overlay, primaryButton, restoreButton, settingsButton}`; `Settings.{alertLayers, alertLayersScreen, bodyAgeToggle, crossSourceNotice, dataPage, dataScreen, deleteAllButton, deleteAllCancel, deleteAllConfirm, diagnosticsButton, diagnosticsClose, diagnosticsPreview, diagnosticsShare, disconnectButton, doneButton, experimentToggle, exportButton, exportShare, hardwareChanges, hardwareChangesScreen, healthSection, importBackupButton, importJournalButton, languageRow, methodsLink, nightSource, notificationPermission, privacyPolicy, privacyPolicyScreen, profileFacts, profilePage, profileScreen, regionPicker, rhythmScreen, rhythmTable, sceneFocus, screen, strainAlertsToggle, version, whoopPage, whoopScreen}`; `Methods.{disclaimer, experimentStatus, screen}`. Only `Settings.doneButton` is unused by tests (it disappears if Settings becomes a pushed page — the constant can stay or be dropped; values of the others must stay).

---

## 9. Old files → fate (replace, don’t keep)

| Old file | Replaced by / fate |
|---|---|
| `App/Paywall/PaywallSheet.swift`, `PaywallContent.swift` | new paywall sheet (NotebookSheet: head, body, footer, states, done entry) |
| `App/Paywall/OfferDetails.swift`, `TrialTermsView.swift`, `IncludedFeatureList.swift` | price figure + facts + verdict list. **Shared with `App/Onboarding/TrialStep.swift`** — replace both in one step or build the onboarding trial ledger (first-launch mock) on the same new components first. |
| `App/Paywall/LockedOverlay.swift` | locked index card + scene hit (Home step); also `AppRootView` DEBUG `locked` |
| `App/Paywall/PurchaseSection.swift`, `PurchaseSectionContent.swift` | Unlock index section |
| `App/Paywall/LockReason+Copy.swift`, `PaywallFailure+Copy.swift` | keep (key switches), update keys/casing |
| `App/Settings/SettingsScreen.swift`, `SettingsRoute.swift` | index root (+ route enum kept) |
| `HealthSettingsSection`, `NightSourceRow`, `CrossSourceNoticeRow`, `SceneFocusSection`, `NotificationSettingsSection`, `NotificationPermissionRow`/`Controls`, `AboutSection`, `LanguageRow`, `DeleteAllSection` | index sections/rows |
| `WhoopSettingsPage`, `WhoopDisconnectDialog`, `ProfileSettingsPage`, `ProfileFactsView`*, `RegionPicker`*, `VO2CalibrationRow`, `SleepRHRReferenceRow`, `HardwareChangesPage`, `AlertLayersPage`, `PrivacyPolicyPage` | notebook pages (no mock — derive). *`ProfileFactsView`, `RegionPicker` are shared with `App/Onboarding/OnboardingProfileStep.swift`; `HealthAccessView`, `WhoopConnectView` live in `App/Onboarding/` and are embedded by Settings. |
| `RhythmSettingsScreen` | walk rhythm page |
| `DataPage`, `DeleteAllConfirmationSheet`, `DiagnosticsSheet`, `PassphraseSheet` | data page, rust delete sheet, notebook sheets; keep `PassphraseRequest`, `FileImportKind`, `BackupFailure+Copy`, `ImportReportText`/`JournalImportOutcomeText` (restyle) |
| `App/Methods/MethodsPage.swift`, `MethodsSectionHeader.swift`, `ExperimentStatusSection.swift`, `Disclaimer.swift` | notebook methods page; `Disclaimer` is also used by onboarding finale + privacy page |
| `App/Chrome/{ChromeColors, ChromeMetrics, SectionCaption, FootnoteText, ActionButtonLabel}` | used by almost every file above (15 files use `ChromeColors`, 15 `ChromeMetrics`, 15 `.sectionCaption()`, 7 `FootnoteText`, `ActionButtonLabel` also in `TrialStep`) — can only be deleted after the last user is rebuilt (final step). |

---

## 10. Risks and open questions (for the plan / for Roger)

- **R1 — Footer buttons vs 3.1.1 terms rule.** The mock (and first-launch) puts Start free trial in a **sheet footer** under a scrolling body. Phase 6 deliberately avoided a persistent bottom bar on the paywall and trial step (`PaywallContent`/`TrialStep` comments: at large text the bar covers the terms while the button stays tappable) and the UI tests assert terms above the button. In the mock only the facts row (14 days / none) is guaranteed above the fold; “what stops after the trial” (verdict list) and the post-trial price wording sit lower or are compressed. Needs a ruling: footer only when the full terms fit (fallback to inline buttons at large Dynamic Type), and define exactly which element carries `Paywall.terms` (it must contain all four disclosures and end above the trial button). Also the onboarding mock’s **four-row ledger** and the paywall’s **facts + verdict list** present the same terms two different ways — unify into one component.
- **R2 — Readouts the current models don’t expose** (pure functions / model fields in AppPresentation): trial day N of 14 and trial end/lock dates (`PurchaseStatus`/`LockPresentation`); Settings price (“Unlock for $8.99”) needs a products load or drop the price; today’s slope tier for Walk rhythm (`ScenePort`); experiment “(38/60)” in Settings (`ExperimentStatusPort`, two factors → one number?); scorecard rates/date for § 9 (`MethodsModel`); “default N” per tier; “3 of 3 on”; RHR default by sex; chapter grouping and § numbering for Methods (changes `MethodsModel.items` order and its tests).
- **R3 — AppCore copy that the new UI contradicts or that the mock needs** (outside “view layer only”; needs owner approval): new § 10 “How body age is figured” (no `MethodsTopic`; the mock’s SRI row “per +10 points, HR 0.87, −1.5 yrs” is **stale vs AgeEngine 3.4.0 quintile knots**, and `MethodsContent.coefficients` repeats the stale linear text); `MethodsContent.dataSources` ¶4 (“only for three seconds after you tap the figure”), `uncertainty` ¶1 (“When you tap the figure…”) and ¶5 (“Calibrating … tapping the figure only shows ‘Calibrating’”), `readingTheScene` ¶1 (“The app has a single screen”) — all contradict D-UI-8 and owner answers 1, 4, 10. Plus `settings.sceneFocus.footer` (tap figure).
- **R4 — Structure changes hidden in the mock:** Settings becomes a pushed page (not a sheet; affects Home, deep link, `Settings.doneButton`); “You” flattened onto the root (breaks tour stop `settings-profile` unless a profile page keeps `profilePage`/`profileScreen`); Apple Health becomes a subpage; WHOOP page, Alert layers, Hardware changes, VO2, RHR, Region, Privacy policy, Passphrase, Diagnostics, cross-source notice, delete-incomplete, import/journal results, refunded and pending states, paywall loading/unavailable/approval have **no mock** and must be designed from the system.
- **R5 — Sequencing with shared components:** paywall terms/included list are shared with the onboarding trial step (plan step 4 before step 5), `ProfileFactsView`/`RegionPicker`/`HealthAccessView`/`WhoopConnectView`/`Disclaimer` are shared Settings↔Onboarding; the locked card lives on Home (step 2) but its content is paywall copy; `ChromeColors`/`ChromeMetrics`/`.sectionCaption`/`FootnoteText` can only go when their last user goes. “Replace, don’t coexist” forces these to move together or in a fixed order.
- **R6 — Casing:** every existing English value in this area is Title Case (“Start Free Trial”, “Restore Purchases”, “Delete All Data”, “Walk Rhythm”, “Night Data”, “Strain Alerts”…); the mock is sentence case throughout. That is a catalog-wide `--replace` decision (all screens), best taken once in the foundation step.
- **R7 — Icon pipeline:** generator scripts other than the `*_marks.py`/`strokes.py` pair are not runnable in-repo (`ui-dirs/notebook.html`); `check` has three geometries; no warning icon exists for the current warning notes; `globe` only in onboarding.
- **R8 — Guards:** `DynamicTypeSourceGuardTests` (`.custom(` forbidden in `App/`; `LockedOverlay` allowance must move with the file), `UIStringCatalogTests.localizedInitializers` (new components), dark tokens for `--rust`/`--edge` missing, paywall `.done` auto-dismiss vs the mock’s done entry (and `OnboardingFlowTests` expectation), restore/purchase failure alerts vs “no toasts” status lines.
