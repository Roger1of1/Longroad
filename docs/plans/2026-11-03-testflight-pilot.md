# TestFlight Pilot: Real Apple Watch Nights Before Launch

Date: 3 November 2026. Status: **approved in principle by Roger on 3 November 2026** ("都按建议" to recommendation 21: a TestFlight
pilot of the Beta build); the build, the start date and the testers' consent are still to be settled with him. Testers: two to
start (one man, one woman), more welcome.

## 1. Why

Every accuracy number Longroad has comes from the replay lab's synthetic people. A pilot answers what simulation cannot:

- **Operations:** do nights arrive, settle and draw every morning; crashes; battery; background delivery (device checks 76–79).
- **Alert load:** how often each tester sees "something's off", amber and red, against the 37.Ω budgets.
- **Plausibility:** does the morning tier and the energy forecast feel right, in the tester's own words.
- **Data for the shadows:** real nights for RD-1's tier scores (lr-inspect section 12), DQ-1 (section 14), CY-1 (section 15,
  device check 80, if the woman tester qualifies) and RD-2 (section 16).

Two people cannot validate a forecast statistically (LP6 protocol section 12 needs about 20). The pilot is an operations and
plausibility check and a source of real nights for the shadow sections; its readings are reported as such and decide nothing
on their own. Any change it suggests goes through the usual route (a preregistration, Roger's decision).

## 2. Build and distribution

- **Scheme:** `Longroad Beta` (Release + `LONGROAD_FREE`: the public experience without any purchase; release doc section 8
  item 14). WHOOP stays hidden.
- **Source:** `main` (`c3f54b8d`, validated on Roger's Mac on 2 November 2026; AgeEngine 3.7.0, RD-1 and DQ-1 recording in
  shadow). The work branch's later shadows (CY-1, RD-2) compute from stored data on the Mac, so the testers' builds need not carry
  them. Later builds replace it as `main` moves; TestFlight updates the testers automatically.
- **Who uploads:** Roger archives `Longroad Beta` in Xcode and uploads it (as for 1.0.0 (872) on 27 October 2026), or the cloud
  session does it through his Mac's Remote Control session (`xcodebuild archive` and `-exportArchive` with his signed-in Xcode
  account) if he prefers.
- **Testers:** an external TestFlight group ("Pilot") with a public link, so friends need no App Store Connect account. The first
  build of a version goes through Beta App Review (usually about a day); the review notes of the release doc (section 5) apply.

## 3. What a tester does (the guide to forward: [release/pilot-tester-guide.md](../release/pilot-tester-guide.md))

- Install TestFlight, open the link, install Longroad, allow Health (and notifications).
- Wear the Apple Watch to bed every night they can; nothing else changes in their routine.
- Look at Home each morning; answer the energy check-in when the app offers it (no extra prompts: LP6-Q8's recommendation).
- Send TestFlight feedback (screenshot + a sentence) for anything confusing or broken.
- Once a week, three questions to Roger (alerts, morning tier, energy forecast; section 5).
- At week 2 and at the end, with consent (section 4): Settings → Data → Export encrypted backup, sent to Roger with the
  passphrase sent separately.

Duration: 4–6 weeks. The CY-1 check (item 80) needs three completed cycles, so for the woman tester it continues past the pilot
if she is naturally cycling, logs periods in Health and wears a Watch with wrist temperature (Series 8 or later, Ultra; not SE).

## 4. Consent and privacy

Longroad itself collects nothing (App Privacy: Data Not Collected). The pilot asks testers to share an encrypted backup with
Roger, by their own action, which holds their health records. Before the first export, each tester agrees in writing (a message
is enough) to: what the backup contains (nights, heart rate, HRV, sleep, temperature, check-ins, cycle data if logged); that only
Roger and the analysis on his Mac read it; that nothing is published that identifies them, and reports keep counts and
differences, never their values (as device check 80 already requires); that it is deleted at the end of the pilot or on request;
and that they can stop at any time. Backups and passphrases travel separately and are never committed to the repository.

## 5. Weekly questions (to Roger, by message)

1. Did any alert ("something's off", amber, red) come this week? Did it make sense (ill, drinking, bad sleep, nothing)?
2. On how many days did the hill (recovery over the last 7 nights: good, normal, low, very low; until 25 December 2026 the words Go, Steady, Care, Recover)
   match how the week felt: most, some, few?
3. Did the energy forecast's sky match your day: most, some, few? Anything that felt wrong?
4. (Optional) battery, anything that broke or confused you.

## 6. Analysis (cloud session, on Roger's Mac)

- Restore each backup into a Debug build on the iOS simulator (Settings → Data → Import backup), copy the simulator's store,
  and run `lr-inspect` on it (sections 8, 10, 12–16; the LP6 trial command reads `.lrbackup` files directly but is a draft
  protocol's tool and reports operations only here). Follow-up for the cloud session: let `lr-inspect` open an encrypted backup
  directly, so the simulator step goes away.
- Report per tester: nights recorded and scored, alerts by layer per week against the budgets, the morning tier's agreement with
  the weekly answers, the shadows' counts (RD-1 scores once 28 cases exist, DQ-1's changed nights, CY-1's cycles, RD-2's alarms),
  battery and bug notes. Counts and differences only.
- Stop rules: a crash, a data loss, or an alert rate far above budget for a tester → tell Roger the same day and ship a fixed
  build before continuing.

## 7. Roger's steps

1. Tell the testers what the pilot is and get their consent (section 4).
2. Upload the Beta build (or ask the cloud session to do it through his Mac).
3. In App Store Connect → TestFlight: create the external group "Pilot", add the build, submit it for Beta App Review, enable the
   public link, and send the link and the guide to the testers.
4. Collect the weekly answers and the two backups; pass them to the cloud session's analysis on his Mac.
