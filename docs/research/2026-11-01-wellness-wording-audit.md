# Wellness Wording Audit (PR-2)

Audit note · 1 November 2026 · branch `claude/sleepy-meitner-fcf9up` (from `5b0c9d37`)

> **Applied on 1 November 2026.** Roger approved the recommendations the same day (decision 12 in
> [progress-before-2026-11-06.md](../history/progress-before-2026-11-06.md)). Done: F1 (the blood pressure push is gone; Apple Watch's notifications are still read and still
> widen body age's range; no in-app line added), F2 (nothing to change: three kinds is true again), F3 (one push per red
> cluster; later red nights update the landing card through a new `notificationUpdated` event, no push), F4 (the push names the
> breathing rate or skin temperature the gate saw), and the suggested wording for F5, F7 (Settings), F8–F11 (F11 also in
> Methods), F12 (the alternative title), F13 (first push only), F14 (the existing check-in link under an acute card), F15, F16
> (the export title; the latent blood-oxygen digest sentence is left as is, to review before the digest ships) and F17. No engine
> output changed then. Section 6's checklist is still a proposal. Line numbers below are those of `5b0c9d37`, before these
> changes.
>
> **F6 and the hypertension read, done on 2 November 2026** (Roger approved the recommendation; AgeEngine 3.7.0): cuff blood
> pressure no longer enters body age and Apple Watch's hypertension notifications are no longer read, so the row
> `detail.bodyAge.metric.systolicBP`, Methods' blood pressure sentences, the purpose string's and the policy's blood pressure
> sentence are gone (open question 3 is settled in favour of the research rule). See docs/history/progress-before-2026-11-06.md, "Body age without
> blood pressure".

Scope: every user-facing sentence in Longroad, in English and Simplified Chinese, checked against the wellness
(non-diagnostic) boundary. This is recommendation **PR-2** of the
[backend and prediction research](2026-11-01-backend-and-prediction-research.md#privacy-wellness-wording-and-app-store-readiness).
**No string, code or test was changed.** Wording is Roger's decision: every row below has a suggested wording to accept
or reject. Notification behaviour (frequency, what the card shows) is reported here because PR-2 covers it. Changing it is an
AppCore change, and in two places a spec change, never an engine output change, unless the row says otherwise.

Sources for the criteria:
- FDA, *General Wellness: Policy for Low Risk Devices*, issued 6 January 2026, as quoted in the illness-and-cycle research pass
  behind the report (its working notes, `03-illness-cycle-signals.md` section 5, are not in the repository; the report's section
  quotes the same lines). The research could open the PDF in one pass but not in another, and it did not read the blood-pressure
  conditions or the EU texts. See the open questions.
- App Review Guideline 1.4.1, as quoted in [the App Store review note](2026-10-22-app-store-review-and-release.md#32-details)
  and [the submission doc, section 9.5](../release/app-store-submission.md#95-health-claims-guideline-141).
- The owner rule in the research report: blood pressure stays context only, generated text never names a condition, and at most
  one notification per red cluster may say that a health professional can help.

## 1. Summary

**What was reviewed:**
- **799 catalog keys** (`tools/strings.py` lists three String Catalogs: `Shared/Localizable.xcstrings` 790,
  `App/AppShortcuts.xcstrings` 6, `App/InfoPlist.xcstrings` 3). Each has English and Chinese, so 1,598 texts.
- **468 Swift copy pairs** (`LocalizedCopy`) in 24 files: notifications, Methods (both builds), the privacy policy, Insights
  report and digest copy, actions, scene vocabulary, widget, focus and Live Activity sentences, experiment and scorecard copy,
  and the age line.
- **Store metadata** in `docs/release/app-store-submission.md` (name, subtitle, promotional text, description, keywords,
  in-app purchase names and descriptions, review notes), plus `docs/privacy-policy.md` and the hosted
  `docs/privacy-site/index.html` and `support.html`.

That is about 1,270 strings, each in two languages. Debug-only screens (`App/Debug`), log lines, code comments, engine identifiers
(for example `TRANSIENT_IMMUNE`) and the developer tool `lr-inspect` are not user-facing and are out of scope.

**Headline:** the word level is clean. No disease name, no "abnormal", no "diagnose / treat / prevent", no "get tested" or
"isolate", and no clinical cut-off appears in either language. The tested word list (`ForbiddenList.wellness`) already enforces
most of this on every catalog. The risks sit one level up, in **what a notification does and how often it fires**:

| Risk | Count | Items |
|---|---|---|
| High | 1 | F1: the "Consider checking your blood pressure" push relays Apple Watch's hypertension notification and asks for a cuff reading |
| Medium | 6 | F2 a fourth notification kind that onboarding and the store text don't list; F3 up to one more acute push a week in a long cluster; F4 the push names only sleeping heart rate; F5 "a short-lived immune response"; F6 systolic blood pressure "adds years" to body age; F7 body age "older than your peers" with a mortality-based method (App Review) |
| Low | 10 | F8–F17: Chinese "急性" and "临床" where the English avoids "acute" and "clinical", "门槛" (threshold), short sleep missing from the look-alikes, the push title, an optional health-professional line, no feel check-in on the card, and three latent strings |

**Notification frequency today (code, not wording):**
- **Acute (strain alert):** one first push per red event. While red nights keep chaining (gaps of 7 days or less), up to one
  **escalation** push in each 7-day window after the first push, with the same text
  (`AcutePushPolicy`, spec 7.1 "红色后同一事件 7 天内最多再报 1 次升级", spec 11). There is at most one acute push a day, sent only
  between 07:00 and 22:00. No push goes out while the user has marked "I'm feeling unwell", or when the event began during such a
  mark. A cluster that settles within 3–4 nights is relabeled in place (R3): the landing card changes and no second push is sent.
  So the answer to "one push per red cluster?" is **no** for clusters longer than a week (F3).
- **Weekly summary:** one per week, Sunday 20:00.
- **Blood pressure prompt:** one per Apple Watch hypertension event (up to 7 days after it), outside every Longroad toggle (F1, F2).
- **Walk nudges:** during focus only.

**Channels and look-alikes:** the acute push and its landing card **list the common look-alikes** (alcohol, travel, hard
training, a recent vaccine, the menstrual cycle, a warm bedroom), plus the night's most likely cause when one is labeled. They
**name only one channel**, sleeping resting heart rate, and give no usual-range numbers, although a red night also needs breathing
rate or skin temperature above range (spec 7.1, secondary gate). The card offers Useful / Not relevant, not the feel check-in
(F4, F14).

## 2. Criteria

| ID | Criterion | Source |
|---|---|---|
| C1 | Names no disease or medical condition | FDA 2026 ("references to specific diseases, clinical conditions, or diagnostic thresholds") |
| C2 | Doesn't call an output abnormal, pathological or diagnostic | FDA 2026, notification carve-out |
| C3 | No clinical thresholds, diagnoses or treatment recommendations | FDA 2026 |
| C4 | No alert or prompt that recommends or requires a specific clinical action | FDA 2026 ("alerts, alarms, or prompts that recommend or require specific clinical action") |
| C5 | No ongoing alerts or monitoring intended to manage a condition | FDA 2026, notification carve-out |
| C6 | A "health professional may help" notice is allowed once, without naming a condition | FDA 2026, notification carve-out |
| C7 | Methodology disclosed for health measurements; remind users to check with a doctor; no blood-pressure measurement from device sensors | Guideline 1.4.1 |
| C8 | No values that mimic clinical ones unless validated; blood pressure stays context only | FDA 2026; research owner rule |
| P1–P4 | PR-2 behaviour: one push per red cluster (P1); show the 2–3 channels that moved, against the user's usual range (P2); list the common look-alikes (P3); offer the one-tap feel check-in (P4) | Research report, PR-2 |

## 3. Findings

Line numbers are on `5b0c9d37`. "Latent" means the copy exists but no screen or push shows it today.

| # | Where | Current EN | Current ZH | Criterion | Risk | Suggested wording (accept or reject) |
|---|---|---|---|---|---|---|
| F1 | `Sources/AppCore/Notifications/NotificationCopy.swift:100–107` (`notification.bloodPressure.title` / `.body`), sent by `NotificationCoordinator.promptBloodPressureCheck` after each settlement; spec 4 and 6.3 | Title "Consider checking your blood pressure". Body "Your Apple Watch gave a blood pressure notification. When you have a moment, take a reading with a blood pressure cuff." | 「可以量一次血压」「你的 Apple Watch 给过一次血压提示。方便的时候，用血压计量一次。」 | C4, C5, C8; research owner rule ("Hypertension notifications are not read, blood pressure stays context only") | **High** | **Recommended: no push.** Apple's own notification already tells the user what to do next, so Longroad repeating it adds a clinical-style prompt and nothing else. If Roger wants a trace, show one in-app line on the Body age page instead: EN "Your Apple Watch sent a blood pressure notification recently, so the body age range is wider for now." ZH 「你的 Apple Watch 近期发过一次血压提示，所以身体年龄的区间暂时更宽。」 Removing the push changes AppCore and spec 6.3 only. Removing the read as well (the research's rule) changes AgeEngine output (the range's upper end +2 years), so it needs a version bump, and the HealthKit purpose string, the privacy policy (in-app, `docs/privacy-policy.md`, hosted page) and Methods then drop "Apple Watch blood pressure notifications". Note the conflict: the research report says these notifications "are not read", but the code reads them (`HealthKitQuerying.hypertensionEventIdentifier`, `AgeInputsBuilder.hasRecentHypertensionEvent`). |
| F2 | `onboarding.notifications.lead`; `settings.notifications.footer`; store description "ALERTS THAT STAY QUIET"; review notes "Notifications, all local" | "Longroad sends only three kinds." / "Strain alerts are rare. If you turn them off, the Sunday summary and the walk reminders during focus still come." / three bullets / three kinds | 「Longroad 只发三类通知。」「负荷提醒很少。关掉它，周日的小结和专注时的起身提醒照常。」 | Accuracy (2.3.1(a)); C7; user control | Medium | If F1 drops the push, nothing changes here. If the push stays: add a fourth onboarding row (label EN "Blood pressure", ZH 「血压」; stamp EN "Only after a watch notification", ZH 「只在手表提示之后」; detail EN "Once, after your Apple Watch sends a blood pressure notification.", ZH 「Apple Watch 发出血压提示后，提醒一次。」), change "only three kinds" to "only four kinds" / 「只发四类通知」, give the push its own toggle, and name it in the store description and the review notes. |
| F3 | `Sources/AppCore/Notifications/AcutePushPolicy.swift` (escalation windows), `AppCoreConstants+Notification.swift:22–24`; spec 7.1 and 11 | (Behaviour) up to one more push in each 7-day window while red nights chain; escalation uses the first push's text | (Same) | C5, P1 | Medium | One push per red cluster: later red nights update the landing card only. If Roger wants the card to say so: EN "Still above your usual range on the night of %@. Nothing new to do." ZH 「%@ 那一夜仍高于你平常的范围。没有新的事要做。」 Needs a spec 7.1 change and AppCore code, with no engine output change. |
| F4 | `notification.acute.change` (`NotificationCopy.swift:70–73`); landing card `App/Screens/NotificationLandingCard.swift` repeats the push | "Your sleeping resting heart rate has been above your usual range for {nights} nights in a row." | 「睡眠静息心率连续 {nights} 晚高于你平常的范围。」 | P2 | Medium | Keep the sentence. Add one for the secondary channel the gate saw: EN "Your {channel} was also above your usual range." ZH 「{channel}也高于你平常的范围。」 ({channel}: "breathing rate" / 「呼吸率」, "skin temperature" / 「皮温」). On the card, reuse the existing contributor lines, which already carry the user's own range (`ReportCopy.contributorMeasured`, for example "Your breathing rate was {value} per minute; your range is {low}–{high}"). Needs the channel passed in `NotificationFacts` (AppCore only). |
| F5 | `notification.acute.revisedTitle` / `.revisedBody` with `notification.label.TRANSIENT_IMMUNE` (`NotificationCopy.swift:92–97, 207`) | "Update: a brief disturbance, now settled" / "Your sleeping resting heart rate came back into your usual range within a few nights, which looks like a short-lived immune response, such as after a vaccine. The earlier alert no longer applies." | 「更新：短暂扰动，已恢复」「睡眠静息心率几晚之内就回到了你平常的范围，看起来是短暂的免疫反应（如疫苗）。之前的提醒不再适用。」 | C1, C2 (infers a cause the app can't observe; "immune response" reads as "fighting something off") | Medium | Title EN "Update: a short change, now settled", ZH 「更新：短暂的变化，已回稳」. Body EN "Your sleeping resting heart rate came back into your usual range within a few nights. Short changes like this often follow a late night, a hard session, drinks or a recent vaccine. The earlier alert no longer applies." ZH 「睡眠静息心率几晚之内就回到了你平常的范围。这样的短暂变化常见于晚睡、大强度训练、饮酒或刚打过疫苗之后。之前的提醒不再适用。」 |
| F6 | `detail.bodyAge.metric.systolicBP` with `detail.bodyAge.effect.addsYears` / `.helps`; Methods `MethodsContent.swift:78, 124` | "Systolic blood pressure" … "Adds years" / "Helps"; Methods: "Blood pressure from a cuff joins in once there are enough readings." and "each +20 mmHg ≈ HR 1.4, inferred from vascular mortality in Lewington 2002; low confidence …" | 「收缩压」…「加岁数」/「加分」；方法页「血压计的读数够了，血压也一并计入。」「每 +20 mmHg ≈ HR 1.4，由 Lewington 2002 的血管死亡推断，置信低……」 | C8; research owner rule ("blood pressure stays context only"); the FDA blood-pressure conditions are unread | Medium | A decision before a wording change: keep cuff blood pressure in body age for 1.0, or leave it out (an AgeEngine output change and bump). If it stays: label EN "Blood pressure (cuff readings)", ZH 「血压（血压计读数）」, so the row says where the number came from. Keep "low confidence" in Methods. |
| F7 | `home.bodyAge.older %lld` / `.younger %lld`; Methods "risk-equivalent age" and "all-cause mortality" (`MethodsContent.swift:66, 134, 165`); `settings.region.footer`, `settings.region.stamp` | "%lld yrs older than your peers"; "Baseline age is a "risk-equivalent age": each measure's hazard ratio (HR) for all-cause mortality …"; "Used for the life table and public holidays." / "Life tables & holidays" | 「比同龄人大 %lld 岁」；「基准年龄用「风险等效年龄」……全因死亡的风险比」；「用于寿命表与公共假日。」「寿命表与假日」 | C7 (risk-style output; App Review appointment question 2) | Medium (App Review), low (FDA) | Keep Home and Methods as they are (methodology disclosure is what 1.4.1 asks for); the submission doc already holds this as Roger's call. Optional for Settings, where no method is explained: EN "Used for age comparisons and public holidays." / "Age comparisons & holidays"; ZH 「用于年龄对照与公共假日。」「年龄对照与假日」. |
| F8 | Methods ZH, `MethodsContent.swift:257` (title), `:265`, `:275`, `:343` | "Everyday reasons behind short-term alerts"; "Nothing from the short-term layer …"; "after a short-term alert"; "on a day with a short-term alert" | 「急性提示的日常原因」「急性层的任何状态……」「一次急性提示之后」「急性提示那天」 | C1 (急性 is the clinical word, as in 急性病; the English avoids "acute" on purpose, and the EN word list forbids it) | Low | 「短期提醒的日常原因」「短期层的任何状态……」「一次负荷提醒之后」「有负荷提醒的那天」 |
| F9 | Methods ZH, `MethodsContent.swift:121` | "(Studenski 2011, pooled from nine cohorts, gait speed measured at study visits in adults 65 and older)" | 「（Studenski 2011，九队列汇总，≥65 岁的临床步速）」 | C3 wording; the EN text avoids "clinical" | Low | 「（Studenski 2011，九队列汇总，≥65 岁人群在研究随访时测的步速）」 |
| F10 | `notification.weekly.worse` / `.better` / `.lower` / `.higher` ZH (`NotificationCopy.swift:113–130`) | "… by more than a meaningful amount." | 「……幅度超过了有意义的门槛。」 | C3 (门槛 reads as "threshold"; it is a personal minimal important change, not a clinical cut-off) | Low | 「……变化大于日常的起伏。」 (EN unchanged) |
| F11 | `notification.acute.everydayReasons`; Methods `acuteBenignCauses`; `offsignal.genericEverydayReasons` | "alcohol, travel, hard training, a recent vaccine, your menstrual cycle, a warm bedroom" | 「饮酒、旅行、大强度训练、疫苗、月经周期、卧室过热」 | P3 (short sleep is the multi-channel look-alike the research names) | Low | EN "alcohol, a short night, travel, hard training, a recent vaccine, your menstrual cycle, a warm bedroom"; ZH 「饮酒、睡得少、旅行、大强度训练、疫苗、月经周期、卧室过热」. Methods gets the same item. |
| F12 | `notification.acute.title` | "Your body is showing signs of strain" | 「身体出现了负荷信号」 | C2 ("signs" echoes "signs and symptoms"; acceptable, and Oura uses it) | Low | Keep, or EN "Your nights point to extra strain", ZH 「这几晚显示身体负荷偏大」 (the same words as onboarding's "When your nights point to unusual strain"). |
| F13 | No such line exists today (the disclaimer is the only doctor reference) | — | — | C6 (optional); 1.4.1's reminder is already met by the disclaimer | Low (optional) | On the **first** push of a cluster only, never on an escalation or card update: EN "If you feel unwell or this continues, a health professional can help." ZH 「如果你觉得不舒服，或这种情况持续，可以找医生或其他健康专业人员聊聊。」 |
| F14 | Landing card (`NotificationLandingCard.swift`) | Useful / Not relevant / Close without answering | 有用 / 无关 / 关掉，不回答 | P4 | Low | Add the existing check-in link (`scene.link.checkIn`, EN "How do you feel?", ZH 「感觉怎样？」) under an acute card. No new string. |
| F15 | `notification.label.LUTEAL` (`NotificationCopy.swift:205`), latent: not in `acuteCauseLabels`, so no push says it | "the luteal phase of your cycle" | 「月经周期的黄体期」 | Plain wording (a physiological term, not a condition) | Low (latent) | EN "the second half of your cycle", ZH 「周期的后半段」, matching `offsignal.reason.lutealPhase`. |
| F16 | `export.audience.doctor` (`ReportCopy+Export.swift:65`); weekly digest metric `bloodOxygen` (`ReportCopy+Digest.swift`); both latent (no screen calls `wellnessExport` or `weeklyDigest`) | "Wellness summary to share with your doctor"; "Over the past {weeks} weeks your blood oxygen has trended lower …" | 「给医生看的健康摘要」；「近 {weeks} 周血氧走低……」 | C5, C8 (a recurring blood-oxygen trend for a clinician reads as monitoring) | Low (latent) | Review again before either ships. Suggestion for the export title: EN "Wellness summary to share", ZH 「可分享的健康摘要」. Leave blood oxygen out of the digest, as the research leaves SpO₂ out of acute decisions. |
| F17 | Methods `transientImmuneCost`, `MethodsContent.swift:278–279` | "… There's no data yet to quantify how often this misses something." | 「……这个漏报代价目前没有数据可以量化。」 | C2 (implies the alert detects a specific thing) | Low | EN "… There's no data yet on how often a real strain gets relabeled this way." ZH 「……这样被撤销的真实负荷有多少，目前没有数据。」 |

## 4. Already fine

- **No condition names, in either language.** The catalogs, Methods (both builds), the privacy policy, the HealthKit purpose string,
  notifications, Insights, actions and experiment copy all pass `ForbiddenList.wellness` (tests in `UIStringCatalogTests`,
  `MethodsContentTests`, `NotificationCopyTests`, `ReportCopyTests`, `HealthReadRegistryTests`, `PrivacyPolicyContentTests`). This
  audit's own scan found no "abnormal", "anomaly", "irregular", "illness", "infection", "fever", "apnea", "AFib", "hypertension",
  「异常」「病」「炎」 or 「感染」 in any user-facing text.
- **Readings are framed against the user's own normal:** "above your usual range", "Within your usual", "Your usual range",
  「高于你平常的范围」. Numbers enter only through placeholders, and the only thresholds named are the user's own band.
- **Alerts describe and suggest rest, nothing clinical:** "Take it easy today and rest well." / 「今天放轻松，好好休息。」 There is
  no "get tested", "isolate", "see a doctor" or treatment wording anywhere.
- **The look-alikes are already listed** in the push, the landing card, Methods ("These alerts only describe changes in your data;
  they aren't a judgment about your health.") and the off-signal report line.
- **No alerts during self-reported illness:** pushes pause while "I'm feeling unwell" is marked, and the footer says so. That
  keeps Longroad clear of "ongoing monitoring" in exactly the case where it would matter.
- **R3 corrects in place:** a cluster that settles is relabeled on the card without a second push. There is a daily cap and a
  07:00–22:00 window.
- **Disclaimer:** "For general wellness only. Not a medical device. Talk with your doctor about medical decisions." /
  「仅供健康参考，非医疗器械；医疗决定请咨询医生。」 on onboarding's last page, Methods and the export. The store description
  ends "does not diagnose, treat or prevent any condition. Talk to a doctor about any health concern." The privacy policy says
  "They don't tell you whether you have any health condition."
- **Store text:** "often comes before feeling run down" is gone; the alert is "A rare heads-up when your nights point to unusual
  strain"; body age is "a weekly wellness estimate shown with its likely range"; no accuracy figure appears.
- **Menstrual cycle:** physiology only ("your menstrual cycle", "the second half of your cycle", "Cycle tracking paused",
  「周期的后半段」). No ovulation, fertility or contraception claim; contraception, pregnancy and lactation are read only
  "to understand your cycle on this device", as the purpose string says.
- **Sleep apnea, breathing disturbances, AFib and ECG:** not read and not mentioned anywhere.
- **VO₂ max:** "Cardio fitness (VO₂ max)", "VO₂ max estimates from the watch"; Methods states the watch's estimate error; the
  lab calibration is optional and called a calibration, not a test result.
- **Body age:** hidden on Home until tapped, always shown with a range, marked "Early estimate" while calibrating, updated
  weekly, and framed against "typical people your age and sex", not a health-optimised ideal.
- **Focus and Live Activity:** "What this session cost your body. It isn't a score."; "HR a bit high" is relative to the user's
  usual.
- **The feel check-in exists** on Home and respects the user ("You feel worse than today's reading. Go with how you feel").

## 5. Open questions

1. **EU wording (before the EU submission).** EU MDR Recital 19 (as we recall it, unverified: software intended for lifestyle and
   well-being applications is not a medical device), Annex VIII Rule 11 and MDCG 2019-11 on software qualification were not
   retrieved in either research pass (EUR-Lex was unreachable). The AI Act's treatment of generated text does not apply today (Longroad generates no text with a
   model). A source pass with EU sites reachable should check F1, F6 and F7 in particular, since EU qualification turns on
   intended purpose as stated in the labelling, which includes the store text and the Methods page.
   Answered by the [EU launch regulatory research](2026-11-01-eu-launch-regulatory.md) (1 November 2026): F1 blocks the EU launch,
   F6 is borderline (leave cuff blood pressure out for 1.0), F7 stays wellness with one added Methods sentence.
2. **FDA blood-pressure conditions.** The 2026 guidance's specific conditions for blood pressure outputs, and the draft guidance
   on cuffless blood pressure (23 January 2026 per the App Store note, unverified there), were not read. F1 and F6 should be rechecked against them; the 2025 warning letter
   to WHOOP concerned a blood-pressure feature.
3. **Which is intended: the research rule or the code?** The research report says "Hypertension notifications are not read";
   spec 4 and 6.3 (2026-10-08) and the code read them, widen body age's range, and send the push. Roger decides; the report or the
   spec then needs a one-line correction.
4. **App Review question 2** (body age, readiness, the mortality-based method) stays open for the appointment, as in the
   submission doc's section 9.5.
5. **The health-professional line (F13):** Roger's taste. FDA allows it once per cluster; nothing requires it.
6. **Chinese text outside the US and EU.** The Chinese strings were held to the same bar as the English ones. A Chinese
   storefront would bring its own rules (NMPA), which were not researched.

## 6. Proposed checklist for CONTRIBUTING's localization section (not applied)

PR-2 asks for a checklist. A draft for Roger to adopt (English; it would replace nothing, only add):

- Name no disease or condition, in either language; describe readings only against the user's own usual range.
- Never call an output abnormal, pathological or diagnostic; never state a clinical cut-off; never tell the user to get tested,
  isolate, see a doctor or change treatment. The disclaimer is the only place that says "medical" / 「医疗」.
- An alert lists the common look-alikes (late drinks, a short night, a hard session, travel, a recent vaccine, the menstrual cycle,
  a warm room) and names the channels that moved, against the user's range.
- At most one push per red cluster; later nights update the card. At most one optional "a health professional can help" line, on
  that first push only.
- Blood pressure stays context only; no new HealthKit medical-notification type is read without Roger's decision.
- Every notification kind is listed in onboarding, Settings, the store description and the review notes.
- Word-list additions, which would make today's F8 and F9 strings fail, so they land together with those fixes: EN "abnormal",
  "abnormality", "pathological", "get tested", "isolate", "quarantine"; ZH 「异常」「病理」「临床」「急性」「隔离」「就医」.
