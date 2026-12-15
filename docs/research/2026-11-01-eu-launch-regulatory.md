# EU Launch Regulatory Research (PR-3, part 2)

Research note · 1 November 2026 · written on `claude/sleepy-meitner-fcf9up` at `154e6d8c`

Scope: what EU law and Apple's EU-specific App Store rules require before Longroad goes on the 27 EU storefronts, which Roger
approved on 1 November 2026 (launch markets: the United States and the EU). This is recommendation **PR-3**, part 2, of the
[backend and prediction research](2026-11-01-backend-and-prediction-research.md#privacy-wellness-wording-and-app-store-readiness),
and it answers open question 1 of the [wellness wording audit](2026-11-01-wellness-wording-audit.md#5-open-questions).
**No code, string or test was changed.** Every change below is a proposal for Roger.

> **Status, 2 November 2026.** Checklist items 2 and 3 (section 8) are done: Roger approved leaving cuff blood pressure out of
> body age for 1.0 and no longer reading Apple Watch's hypertension notifications (AgeEngine 3.7.0; docs/history/progress-before-2026-11-06.md, "Body age without
> blood pressure"). Item 1 was done on 1 November (decision 12, F1).

This is legal research for a product team, not legal advice. Where the law leaves a real choice (who is the GDPR controller of
on-device data, whether Roger needs an EU representative), the note says so and recommends asking counsel.

**How the sources were read.** EUR-Lex answers this environment with a bot check, so the Official Journal texts were taken from
the Publications Office's Cellar repository, which serves the same Official Journal documents (English XHTML, by CELEX number).
MDCG documents came from the Commission's health site, EDPB guidelines from edpb.europa.eu, Apple's rules from
developer.apple.com, all on 1 November 2026. Quotes are verbatim. Section 9 lists what could not be checked against a primary
source.

## 1. Summary

**Verdict.** Longroad as labelled today is a wellness product, not a medical device. The MDR excludes "software intended for
life-style and well-being purposes" (Recital 19), and qualification turns on the intended purpose that the manufacturer states
(Article 2(12)). One function crosses the line: the push that relays Apple Watch's hypertension notification and asks for a cuff
reading. Two more sit close to it: cuff blood pressure "adding years" to body age, and body age's framing as a mortality-risk
age. The AI Act asks nothing of Longroad today. The European Health Data Space asks nothing of an app that claims no
interoperability with electronic health record systems. The GDPR and the Cyber Resilience Act do ask for a few things now.

### 1.1 What blocks an EU launch (our assessment)

1. **The blood-pressure push (audit F1).** Apple's hypertension notifications are a regulated medical feature. A push that relays
   one and asks the person to "take a reading with a blood pressure cuff" can be read as an accessory that "directly assist[s] the
   medical functionality" of that feature (MDR Article 2(2); accessories are "devices", Article 1(4)), or as a prompt to a
   diagnostic step. The CJEU qualifies software function by function: software is a device "in respect of that function"
   (C-329/16, *Snitem*). If this push ships, the "No" answer to Apple's regulated medical device question would be hard to
   defend. **Drop it** (decision 12's recommendation; AppCore and spec 6.3, no engine change).
2. **Two App Store Connect gates.** Trader status under the Digital Services Act must be declared and verified: apps without it
   have been removed from the EU App Store since 17 February 2025 (Apple, 16 January 2025). Roger reports the verification done
   (release plan section 7); it needs a check. The regulated medical device status (answer: No) has been required for new Health &
   Fitness apps in the EEA, UK and US since 26 March 2026 (Apple, 26 March 2026).
3. **The privacy policy lacks the GDPR's minimum information.** Whatever the answer on on-device data (section 5), Roger is the
   controller of support emails and of any diagnostics report a person sends him. GDPR Article 13 then requires "the identity
   and the contact details of the controller", the legal basis, the person's rights and "the right to lodge a complaint with a
   supervisory authority". Today's policy has none of these; it says only "contact us through the support link on Longroad's
   App Store page".

Strongly recommended before the EU storefronts open: the rest of decision 12 (one push per red cluster, F3; the secondary
channel named, F4; F5 and F17 wording); cuff blood pressure left out of body age for 1.0, or at least no "Adds years" on its
row (F6); no longer reading the hypertension notifications into body age's range; a short intended-purpose statement used in
every piece of labelling (section 2.2); accurate diagnostics-report wording (section 5.3); and a one-page procedure for the Cyber
Resilience Act's vulnerability reporting, which has applied since 11 September 2026 (section 7.1).

### 1.2 What Roger must do himself

In App Store Connect:

1. **Business → Agreements → Compliance → Digital Services Act:** confirm the status is "trader" and verified, and check the
   address, phone number and email address that Apple will show on the EU product page. An individual may show a P.O. box, with
   a document that links him to it.
2. **App Information → App Store Regulations & Permits → Regulated medical device:** select **No** for the EEA and the US (and
   the UK if it is ever added). This is accurate only once the blood-pressure push is gone.
3. **Same section, optional:** add a **Labels and Markings URL**. The support page is the natural target (section 7.3).
4. **Age rating:** "Health or Wellness Topics" = Yes, "Medical or Treatment Information" = None, giving 9+ (unchanged from the
   release doc). "None" is defensible only without the blood-pressure push.
5. **Pricing and Availability:** pick the 27 EU storefronts and the US explicitly. Adding Iceland, Liechtenstein and Norway (the
   rest of the EEA) is optional and changes none of the answers above.
6. Republish the hosted privacy policy (`Roger1of1/longroad-privacy`) once its text is updated. The URL stays the same.

Outside App Store Connect:

7. **Answer decision 12** (progress, open decisions), plus a new sub-question: stop reading the hypertension notifications into
   body age (an AgeEngine output change and bump).
8. **Say where he is established** (country) and whether he sells as an individual or a company. That decides whether he needs an
   EU representative under GDPR Article 27, an EU "responsible person" if the product safety regulation applies to apps (GPSR
   Article 16), and who answers for the app under the new Product Liability Directive (Article 8(1)(c)). With counsel if he is
   outside the EU.
9. **Supply the controller details for the privacy policy:** name and email address at least; a postal address too if he wants
   one (the trader address is public on the EU product page anyway).
10. **Note the CRA reporting route:** ENISA's Single Reporting Platform, live since 11 September 2026. Nothing to file unless
    Longroad has an actively exploited vulnerability.
11. Optional: a short review by an EU regulatory lawyer of body age's framing and of the GDPR controller question before the EU
    release.

### 1.3 What wording to change

The checklist in section 8 maps each item to files and keys. In short:

- **Remove** the blood-pressure push copy (`notification.bloodPressure.*`).
- **Add an intended-purpose statement** that mirrors the MDR's list of medical purposes. Store description, last paragraph,
  suggested: "Longroad is a general wellness app. It is not a medical device and is not intended to diagnose, prevent, monitor,
  predict or treat any disease or condition. Talk to a doctor about any health concern." The current text names only "diagnose,
  treat or prevent"; Article 2(1) also lists monitoring, prediction and prognosis.
- **Methods:** one paragraph on what the app is for; one sentence that body age "doesn't predict how long you will live or your
  risk of any disease"; the alert's statistics without "false alarm" and "misses something" (F17); F5's "short-lived immune
  response" replaced as the audit suggests.
- **Body age:** cuff blood pressure out for 1.0, or relabelled without "Adds years" (F6).
- **Diagnostics report and privacy policy:** "contains no health values" becomes accurate about the monthly alert counts.
- **Privacy policy:** a new section with the controller's identity and contact details, legal bases, rights and the right to
  complain (all three copies, which `PrivacyPolicyContentTests` keeps word for word the same).
- **Store description:** say plainly that Longroad needs an Apple Watch worn to sleep (consumer law, section 7.5).
- Latent copy, before it ever ships: "Wellness summary to share with your doctor" (F16).

### 1.4 Output by output

| Output | Medical device? | Why | Keeps it wellness | Would tip it over |
|---|---|---|---|---|
| Hillside (slope tier, figure, weather), energy forecast, weekly summary, walk nudges, focus cost, feel check-in, personal experiment | No | Lifestyle and well-being purpose (Recital 19); measuring body function "without any medical use" (C-219/11, para 31); no disease named | Describing readings against the person's own range; suggesting easier or more active days | Naming a condition; clinical thresholds |
| Strain alert, after decision 12 (one push per red cluster, the channels that moved, look-alikes listed, "Take it easy today") | No, with care | Software "must have a medical purpose on its own" (MDCG 2019-11 rev.1, section 3.1); the alert's stated purpose is rest when nights point to strain | No illness or infection words; no accuracy claim; one push per cluster; look-alikes; "not a judgment about your health" | "Early signs of illness", fever, testing or isolation advice, detection rates, alerts sent to a clinician |
| Body age ("risk-equivalent age", "older than your peers") | No, but closest to the line | No disease is predicted, no clinical action is suggested; but individual risk scores from physiological data are typical MDSW (MDCG 2019-11 section 6.1, 10-year cardiovascular risk app) | A sentence that it predicts neither lifespan nor disease risk; veiled, with a range; peers, not norms | "Heart age", "cardiovascular risk", life expectancy shown, "see a doctor" when high |
| Cuff blood pressure "Adds years" (F6) | Borderline | Blood pressure is a "vital physiological parameter" (MDCG 2019-11 section 4.2.1); "Adds years" is a verdict on it | Leave it out for 1.0 (owner rule: blood pressure stays context only) | Values marked high or low, thresholds |
| Hypertension notification push (F1) | Likely yes, for that function | Assists a medical device's medical function (Article 2(2)); prompts a diagnostic step | Remove it | — |
| Hypertension notification widening body age's range | Low risk | No medical purpose of its own, but it makes a wellness output depend on a medical device's output | Stop reading it (research rule) | Using it to flag or score blood pressure |
| Cycle data (baselines only) | No | No fertility output; "devices for the control or support of conception" are deemed devices (Article 2(1)) | Never show an ovulation day or fertile window | A fertile window (MDCG 2019-11 Annex IV: such an app is MDSW) |
| Latent "Wellness summary to share with your doctor" (F16) | Risky if shipped as is | Information meant for a clinician's decisions is Rule 11(a) ground (MDCG 2019-11 Annex I(b)) | "Wellness summary to share", no blood-oxygen trend | Clinical framing, EHR wording |

## 2. Medical device qualification (MDR, Regulation (EU) 2017/745)

### 2.1 The test

- **Definition, Article 2(1):** a medical device is software among other things "intended by the manufacturer to be used ... for
  one or more of the following specific medical purposes: — diagnosis, prevention, monitoring, prediction, prognosis, treatment
  or alleviation of disease, ... — investigation, replacement or modification of the anatomy or of a physiological or
  pathological process or state". Also "deemed to be medical devices": "devices for the control or support of conception".
- **Intended purpose, Article 2(12):** "the use for which a device is intended according to the data supplied by the
  manufacturer on the label, in the instructions for use or in promotional or sales materials or statements and as specified by
  the manufacturer in the clinical evaluation". For Longroad that is the store text, onboarding, the Methods page, the support
  page and the review notes.
- **Recital 19:** "software in its own right, when specifically intended by the manufacturer to be used for one or more of the
  medical purposes set out in the definition of a medical device, qualifies as a medical device, while software for general
  purposes, even when used in a healthcare setting, or software intended for life-style and well-being purposes is not a
  medical device."
- **Accessories, Articles 2(2) and 1(4):** an accessory is "intended by its manufacturer to be used together with one or several
  particular medical device(s) to specifically enable the medical device(s) to be used in accordance with its/their intended
  purpose(s) or to specifically and directly assist the medical functionality of the medical device(s)". Article 1(4): medical
  devices and accessories "shall hereinafter be referred to as 'devices'".
- **Annex VIII, Rule 11 (section 6.3):** "Software intended to provide information which is used to take decisions with diagnosis
  or therapeutic purposes is classified as class IIa, except if such decisions have an impact that may cause: — death or an
  irreversible deterioration of a person's state of health, in which case it is in class III; or — a serious deterioration of a
  person's state of health or a surgical intervention, in which case it is classified as class IIb. Software intended to monitor
  physiological processes is classified as class IIa, except if it is intended for monitoring of vital physiological parameters,
  where the nature of variations of those parameters is such that it could result in immediate danger to the patient, in which
  case it is classified as class IIb. All other software is classified as class I." Rule 11 only classifies; it applies once
  software already qualifies.
- **Court of Justice.** *Brain Products* (C-219/11, 22 November 2012): a product for investigating a physiological process is a
  medical device "only if it is intended for a medical purpose" (ruling); "many sports goods which enable the functioning of
  certain organs in the human body to be measured without any medical use" are not devices (para 31). *Snitem and Philips France*
  (C-329/16, 7 December 2017): software is a device "in respect of that function" when one of its functions has a medical
  purpose (ruling), so each output is assessed on its own.
- **MDCG 2019-11 rev.1** (*Qualification and classification of software*, October 2019, revision 1 June 2025, the current
  version on the Commission's MDCG page):
  - Section 3: "Crafting a well-defined and clear intended purpose is paramount". Section 3.1: "Software must have a medical
    purpose on its own to be qualified as a MDSW"; "software only intended for non-medical purposes ... such as ... wellness or
    fitness apps, do not qualify as MDSW"; and "the risk of harm to patients ... is not a criterion on whether the software
    qualifies as a medical device".
  - Examples that do qualify, because of their medical purpose: a "smartwatch app, which is intended to send alarm notifications
    to the user and/or health practitioner when it recognises irregular heartbeats for the purpose of detecting cardiac
    arrhythmia" (section 3.2, note 1); "MDSW intended for self-monitoring of blood pressure" with a cuff it controls (note 2);
    an app adding "trend analysis, personalized risk assessments, or health condition monitoring" to a home glucose meter
    (note 4); an "app that provides a 10-year risk of cardiovascular disease from data input by a lay user" (section 6.1); "a
    software module generating alarms based on the monitoring and analysis of patient specific physiological parameters"
    (Annex I(d)); an app "intended to support conception by calculating the user's fertility status" (Annex IV, class I under
    Rule 11(c)).
  - Rule 11(a) (section 4.2.1): "a device intended to prevent the risk of illnesses or pathologies by analysing physiological
    parameters (e.g. ... analysis of arterial stiffness, etc.) can be considered as a device providing information which is used
    to take decisions with diagnosis purpose". Rule 11(b): "Vital physiological processes and parameters include, for example,
    respiration, heart rate, cerebral functions, blood gases, blood pressure and body temperature."
  - Section 8: "A change to or the addition of functionality to a software may lead it to be qualified as MDSW". Every new
    feature needs this check again.
- **Manual on borderline and classification, version 5 (April 2026).** Two software entries. A smartphone app's STI "risk
  calculator" is not a device because "the risk calculation is based on indirect criteria and not on physiological parameters"
  (1.1.9.1): the contrast implies that a personal risk calculation from physiological parameters, for a disease, would be one.
  Medical calculators of risk scores and prognostic outcomes are devices, "at least class IIa" under Rule 11 (1.1.9.2, 1.2.11.1).
  The section on general consumer products (1.1.8) has no entries.
- **MDCG 2025-4** (June 2025, apps on online platforms) recommends that app platforms "create a clear delineation in their
  libraries between MDSW apps and health apps with no intended medical purpose" (section 4.2). Apple's regulated medical device
  declaration (section 6.2) is that delineation.

### 2.2 Longroad's intended purpose as labelled today

Every public text points the same way:
- Store description: "Longroad is a general wellness app. It is not a medical device and does not diagnose, treat or prevent any
  condition. Talk to a doctor about any health concern." The alert: "A rare heads-up when your nights point to unusual strain."
  Body age: "a weekly wellness estimate shown with its likely range".
- Onboarding's last page, Methods and the export: "For general wellness only. Not a medical device. Talk with your doctor about
  medical decisions." Methods on the alerts: "These alerts only describe changes in your data; they aren't a judgment about your
  health."
- Privacy policy: "They don't tell you whether you have any health condition." The support page and the review notes say the
  same. Primary category Health & Fitness, secondary Productivity.

The audit's word level holds: no condition names, no "abnormal", no clinical cut-offs in either language. Four gaps remain:

1. **No positive statement of purpose.** The labelling says what Longroad is not, never what it is for. MDCG 2019-11 asks for an
   intended purpose that is "well-defined and clear". Suggested paragraph for Methods' disclaimer section and the support page:
   EN "What Longroad is for: noticing patterns in your own sleep, activity, recovery and energy, and planning easier or more
   active days. It is not intended to diagnose, prevent, monitor, predict or treat any disease or condition." ZH 「Longroad 的用途：
   帮你留意自己睡眠、活动、恢复与精神头的规律，安排轻松些或活跃些的日子。它不用于诊断、预防、监测、预测或治疗任何疾病或健康问题。」
2. **The disclaimer's verbs are the US set.** "Diagnose, treat or prevent" leaves out "monitoring, prediction, prognosis" from
   Article 2(1). The suggested store sentence in section 1.3 adds them.
3. **Detector language in Methods.** "It raises a false alarm about once every 120 nights on average, or roughly three
   meaningless alerts a year" (`MethodsContent.swift:264`) and "how often this misses something" (`:278`, F17) imply the alert
   detects a specific thing. Suggested: "With no real change behind it, the detector raises an alert about once every 120 nights,
   roughly three a year." F5's "short-lived immune response" infers a process the app cannot observe.
4. **The internal yardstick is infection.** Spec 7.1 and the replay results measure the strain alert by "infection-cluster
   detection" (for example 「感染簇检出 67%」). The repository is private and these are design records, not labelling. But a
   market-surveillance request reaches technical documentation, and any public use of such a figure would state a disease
   purpose ("prediction ... of disease"). Keep that metric out of every public text, review note and marketing message; describe
   validation in public as alerts per person-year and the look-alikes they come from.

### 2.3 Output by output

**Hillside, energy forecasts, weekly summary, walk nudges, focus, feel check-in, personal experiment.** Not devices. They describe
the person's own sleep, load and energy and suggest easier or more active days: "life-style and well-being purposes" (Recital
19), the sports-goods case of *Brain Products* (para 31). The energy forecast is a prediction of alertness, and Article 2(1)
speaks of "prediction ... of disease". The weekly summary's 「门槛」 (F10) should go, since the change is personal, not a clinical
cut-off.

**Strain alert (F3, F4, after decision 12 as recommended).** The alert reads heart rate, respiratory rate and skin temperature,
which MDCG 2019-11 calls vital parameters, and it alerts. The examples that qualify (the arrhythmia smartwatch app, the alarm
module) do so because of a medical purpose: "for the purpose of detecting cardiac arrhythmia". Longroad's stated purpose is
different: nights that point to strain, a suggestion to rest, common everyday causes listed, "not a judgment about your health".
Without a medical purpose, Rule 11(b) never comes into play. Decision 12 strengthens this. One push per red cluster removes the
weekly escalation that looks like ongoing monitoring. Naming the channels that moved, against the person's own range, describes
the data. The look-alikes (alcohol, a short night, travel, hard training, a recent vaccine, the cycle, a warm room) show that no
cause is being diagnosed. The optional "a health professional can help" line (F13) does not change this, provided it names no
condition and appears at most once per cluster; nothing requires it. What would tip the alert over: any illness, infection or
fever wording; "early warning"; a detection rate; advice to test, isolate or see a doctor because of the alert; sharing alerts
with a clinician; marketing to people with a condition; adding blood-oxygen alerts.

**Body age (F7).** The output closest to the line. It is an individual number built from physiological measurements (VO₂ max,
sleeping heart rate, sleep regularity, walking speed, cuff blood pressure), weighted by all-cause mortality hazard ratios and
explained in Methods as a "risk-equivalent age". MDCG 2019-11 treats personal risk scores as MDSW when their purpose is medical:
the 10-year cardiovascular risk app (section 6.1), the arterial-stiffness example under Rule 11(a) (section 4.2.1). The Borderline
Manual contrasts physiological parameters with behaviour (1.1.9.1). What keeps body age outside: it predicts no disease
(all-cause mortality is not a disease, and Article 2(1) reads "prediction, prognosis ... of disease"); it suggests no clinical
decision; it is a weekly wellness estimate, hidden until tapped, shown with a range and compared with "typical people your age
and sex". "Older than your peers" is a population comparison, not a diagnosis. Methods' disclosure of the hazard ratios is
methodology, which App Review 1.4.1 asks for; it should stay. Add one sentence after Methods' body-age paragraphs (`:66`, `:78`):
EN "Body age compares your fitness and sleep habits with typical people your age and sex. It doesn't predict how long you will
live or your risk of any disease." ZH 「身体年龄是把你的心肺适能与睡眠习惯跟同龄、同性别的典型人群比较。它不预测寿命，也不估计任何疾病的风险。」
Tipping points: "heart age" or "cardiovascular age", a disease named next to the number, life expectancy or the microlife shown to
the person, a prompt to see a doctor when body age is high.

**Cuff blood pressure in body age (F6).** Blood pressure is the textbook risk factor, and MDCG 2019-11 lists it among vital
parameters (section 4.2.1). Longroad does not control a cuff or track blood pressure, so the self-monitoring example (section 3.2,
note 2) does not fit. But a row "Systolic blood pressure ... Adds years" is a judgment of the person's blood pressure. For the EU
the safer course is the research report's owner rule, "blood pressure stays context only": leave cuff readings out of body age
for 1.0 (an AgeEngine output change and version bump). If Roger keeps them: no blood-pressure value on screen, no "Adds years" or
"Helps" on that row, the label "Blood pressure (cuff readings)", and "low confidence" kept in Methods.

**Apple Watch hypertension notifications.** Apple's feature is regulated: by press reports, FDA-cleared in September 2025 and
authorised in the EU (neither checked on a primary source, section 9).
- *The push (F1).* It relays Apple's notification and asks for a cuff reading. Article 2(2)'s accessory test, "to specifically
  and directly assist the medical functionality", fits a follow-up measurement prompt closely, and the prompt recommends a
  specific diagnostic step. Under *Snitem* that one function can be a device on its own. **Remove it before the EU launch.**
- *The range widening.* Body age's upper bound grows by 2 years for 90 days after a notification (`AgeIntervalPropagator.swift:47`).
  It has no medical purpose of its own, so the risk is low. But it ties a wellness number to a medical device's output, and the
  purpose string, the privacy policy and Methods say so. The research report's rule is "Hypertension notifications are not read".
  Recommended: stop reading them (AgeEngine output change; the purpose string, three policy copies and Methods drop "Apple Watch
  blood pressure notifications"). That also settles the audit's open question 3 in favour of the research rule.

**Cycle data.** Read only to keep baselines fair; the app shows no fertile window, ovulation day or contraception advice, and no
such wording exists in the catalogs. Keep it so. Research item CY-2 (temperature-anchored ovulation) may estimate ovulation
internally, but must never display it: a fertility-status app is MDSW (MDCG 2019-11 Annex IV), and conception support is a deemed
medical purpose (Article 2(1)).

**Latent wellness export (F16).** "Wellness summary to share with your doctor" invites clinical use. Decision support for
"diagnosis, prognosis, monitoring and treatment of individual patients" qualifies (MDCG 2019-11 Annex I(b)). Before it ships:
"Wellness summary to share", without the blood-oxygen trend.

### 2.4 What qualification would cost

If any function qualified, Rule 11(a) or (b) would put it in at least class IIa (MDCG 2019-11 section 4.2.1; Borderline Manual
1.1.9.2), which needs a notified body (Article 52), plus a quality management system, clinical evaluation (Article 61), a person
responsible for regulatory compliance (Article 15), registration and a Single Registration Number (Article 31), an authorised
representative for a manufacturer outside the EU (Article 11), and Apple's declaration answered "Yes" with the SRN, an
instructions-for-use URL and the intended purpose statement. That is months to years of work, so the wording and behaviour above
are the cheap route.

## 3. AI Act (Regulation (EU) 2024/1689, as amended by Regulation (EU) 2026/1744)

### 3.1 Today: nothing applies in substance

- **Is any engine an "AI system"?** Article 3(1): a machine-based system that "infers, from the input it receives, how to generate
  outputs such as predictions, content, recommendations, or decisions". Recital 12 excludes "simpler traditional software systems
  or programming approaches" and "systems that are based on the rules defined solely by natural persons to automatically execute
  operations". The Commission's *Guidelines on the definition of an artificial intelligence system* (C(2025) 5053 final, 29 July
  2025) put outside the definition systems that approximate "traditional, well established optimisation methods, such as linear
  or logistic regression" (para 42), "basic data processing" (46), descriptive analysis (47), "classical heuristics" (48) and
  "simple prediction systems" (49–51). Longroad's engines are rules and established statistical filters written by people (CUSUM,
  a state-space filter, the two-process sleep model, published hazard ratios), with per-person baselines estimated inside those
  fixed models. Our reading: they fall largely outside the definition. The personal calibration and learning labels come closest.
- **Even if some part counted,** no obligation would follow except Article 4, which Regulation (EU) 2026/1744 replaced with:
  "Providers and deployers of AI systems shall take measures to support the development of AI literacy of their staff ... This
  obligation does not require providers or deployers to guarantee any specific level of AI literacy of any individual." For a
  one-person team this costs nothing.
- **Not high-risk.** Article 6(1) needs both a product under Annex I legislation (the MDR is there) and a required third-party
  conformity assessment. A wellness app is neither. The Annex III areas (biometric identification, employment, credit and so on)
  do not fit.
- **Article 50 is not triggered.** No chatbot (50(1)), no generated content (50(2)), no deepfake or public-interest text (50(4)).
  Emotion recognition (50(3)) is "an AI system for the purpose of identifying or inferring emotions or intentions of natural
  persons on the basis of their biometric data" (Article 3(39)). Recital 18 says the notion "does not include physical states,
  such as pain or fatigue". The energy forecast and the figure's spirit model fatigue and alertness; the feel check-in is
  self-report. None of the prohibitions in Article 5 is relevant.

### 3.2 If on-device Foundation Models wording is added later (FM-1)

- **Role.** Longroad becomes the provider (Article 3(3)) of an AI system built on Apple's general-purpose model. Apple carries the
  model obligations (Chapter V). The person using the app is not a deployer: Article 3(4) excludes use "in the course of a
  personal non-professional activity", and Article 2(10) frees such users from deployer obligations.
- **Article 50(2), marking:** "Providers of AI systems ... generating synthetic audio, image, video or text content, shall ensure
  that the outputs of the AI system are marked in a machine-readable format and detectable as artificially generated or
  manipulated." Exception: "to the extent the AI systems perform an assistive function for standard editing or do not
  substantially alter the input data provided by the deployer or the semantics thereof".
- **Article 50(1)** applies only if the feature lets people converse with the model. **Article 50(5):** the information is given
  "at the latest at the time of the first interaction or exposure" and "shall conform to the applicable accessibility
  requirements".
- **Dates.** Article 50 sits in Chapter IV and has applied since **2 August 2026** (Article 113). Regulation (EU) 2026/1744
  (8 July 2026, OJ L 24.7.2026, in force on the third day after publication) added Article 111(4): systems "placed on the market
  before 2 August 2026" have until **2 December 2026** for Article 50(2). A feature added after launch gets no transition: it must
  comply on its first day. The same regulation moved the high-risk dates to 2 December 2027 (Annex III) and 2 August 2028
  (Annex I), which do not concern Longroad.
- **Guidance.** The Commission published the final, voluntary *Code of Practice on marking and labelling of AI-generated content*
  on 10 June 2026 (press release IP/26/1328) and said it "will be complemented by Commission guidelines" (reported adopted in July
  2026; not read, section 9).
- **What it means for FM-1's design.** The deferred plan (guided generation over vetted phrases, a deny list, template text on any
  error, on-device only) already limits the model to choosing among vetted sentences. Whether such selection counts as
  "generating synthetic ... text", or falls under the "do not substantially alter ... the semantics" exception, is untested.
  The safe design: a visible line where generated text appears (for example "Written on this iPhone with on-device AI"), and a
  machine-readable marker wherever such text leaves the app (a shared report's metadata). Generated text is labelling under the
  MDR too, so the wellness word list and this note's tipping points apply to model output, and the Private Cloud Compute model
  stays out (the on-device promise).

## 4. European Health Data Space (Regulation (EU) 2025/327)

- **Longroad is a "wellness application"** (Article 2(2)(ab)): "any software ... intended by the manufacturer to be used by a
  natural person, for the processing of electronic health data, specifically for providing information on the health of natural
  persons, or the delivery of care for purposes other than the provision of healthcare." It processes "personal electronic health
  data" ("data concerning health and genetic data, processed in an electronic form", Article 2(2)(a)).
- **Obligations arise only with an interoperability claim.** Article 47(1): "Where a manufacturer of a wellness application claims
  interoperability with an EHR system ... such wellness application shall be accompanied by a label". For software-only apps the
  label "shall have a digital format and shall be shown in the application itself" (47(6)) and lasts at most three years (47(5)).
  Article 48(1): manufacturers "may claim interoperability" only if the common specifications (Article 36) and Annex II are met,
  and must then inform users; 48(2) forbids automatic sharing. Article 49(2): such apps are registered in the EU database before
  being placed on the market. Recital 49: "a certification scheme for these applications would not be proportionate", and the
  labelling scheme is for apps "for which interoperability with EHR systems is claimed".
- **Dates (Article 105).** The regulation applies from 26 March 2027. Articles 47, 48 and 49 apply from **26 March 2029** for
  the priority data categories of Article 14(1)(a)–(c) and from **26 March 2031** for (d)–(f). Chapter IV (secondary use) applies
  from 26 March 2029.
- **An app that claims no interoperability** carries none of these obligations. Recital 50 lets Member States "regulate other
  aspects of the use of wellness applications" under national law; none was researched.
- **Secondary use.** A person "developing or manufacturing wellness applications" can be a "health data holder" (Article 2(2)(t))
  who must make "data from wellness applications" available (Article 51(1)(i)). But Article 50(1) exempts "natural persons" and
  microenterprises, unless a Member State extends the duty by national law (50(2)). And Longroad holds no data anywhere but on
  the person's phone. Revisit only if Longroad ever adds a server or Roger's company outgrows a microenterprise.
- **What not to say:** "works with your health record", "send to your doctor's system", "EHR", "interoperable with", "EHDS
  compliant". An encrypted backup or a plain summary is not an interoperability claim.

## 5. GDPR for on-device health data (Regulation (EU) 2016/679)

### 5.1 Is Roger a controller of data that never leaves the phone?

Longroad processes "data concerning health" (Article 4(15)) of identifiable people. The question is who the controller is, the
person who "determines the purposes and means of the processing" (Article 4(7)).

- **Reading A: not Roger.** He receives nothing. The person runs the app on their own phone for their own purposes, which the
  household exemption covers for that person (Article 2(2)(c)). On the ePrivacy side, the EDPB treats local processing as "gaining
  access" only when the result "is made available to a third-party, for example sent back over the network to a server"
  (Guidelines 2/2023 on the technical scope of Article 5(3) ePrivacy Directive, version 2.0, 7 October 2024, paras 52–53).
- **Reading B: Roger, even without access.** Recital 18: the GDPR "applies to controllers or processors which provide the means
  for processing personal data for such personal or household activities". EDPB Guidelines 07/2020 on controller and processor
  (version 2.1), para 45: "It is not necessary that the controller actually has access to the data that is being processed." The
  CJEU (C-683/21, *Nacionalinis visuomenės sveikatos centras*, 5 December 2023, ruling point 1): an entity that "participated in
  the determination of the purposes and means of the processing of personal data carried out through that application may be
  regarded as a controller ... even if that entity has not itself performed any processing operations". Roger decides what the app
  reads, computes and keeps, and why.
- **Assessment.** No EDPB guideline or CJEU judgment addresses a purely on-device app whose developer never receives data, and
  Reading B cannot be ruled out. The cheap course is to meet the information and rights duties anyway; the costly duties
  (representative, impact assessment) are where counsel helps. Roger is **certainly** the controller of support emails, of any
  diagnostics report a person sends him, and of the crash reports Apple passes on.

### 5.2 The privacy policy against Article 13

| Article 13 | Today (`PrivacyPolicyContent.swift`, `docs/privacy-policy.md`, `docs/privacy-site/index.html`) | Needed |
|---|---|---|
| 1(a) identity and contact details of the controller (and representative) | Missing: "contact us through the support link on Longroad's App Store page" | Roger's name (or company) and email; representative if one is appointed |
| 1(c) purposes and legal basis | Purposes yes; legal basis no | On-device: Article 6(1)(b), to provide what the person asked for; health data: Article 9(2)(a), explicit consent through the Health permission for each type, withdrawn in Health. Support mail: Article 6(1)(b) or (f) |
| 1(e) recipients | Implicit (none; Apple for purchases and crash reports) | State it |
| 2(a) storage period | On-device: until deleted (stated). Support mail: not stated | A retention period for support mail, for example 12 months |
| 2(b) rights of access, rectification, erasure, restriction, objection, portability | Deletion and export described; rights not named | One paragraph naming them and how (on the phone; by email for support mail) |
| 2(c) withdrawing consent | Health → Sharing → Apps (stated) | Keep; say it is withdrawing consent |
| 2(d) complaint to a supervisory authority | Missing | One sentence |
| 2(f) automated decision-making | Not stated | State there is none with legal or similarly significant effects |

Suggested new section, "Who is responsible and your rights", for all three copies (`PrivacyPolicyContentTests` requires the
in-app text and `docs/privacy-policy.md` to match word for word, and the hosted page follows them).

### 5.3 Exports, diagnostics and Delete All Data

- **Exports.** The encrypted backup goes only where the person sends it, so it stays their own processing. Portability (Article 20)
  covers data the person "provided" under consent or contract; their raw data remain in Apple Health, which has its own export,
  and the backup moves their Longroad data to a new iPhone. No change needed. The support page already asks people not to send
  health data.
- **Diagnostics report.** It holds per-month counts of strain alerts and weekly summaries ("Notifications sent", PR-3) and counts
  by event kind (check-ins, findings). Sent by email, these are personal data, and monthly strain-alert counts plausibly "reveal
  information about [the person's] health status" (Article 4(15)). The report header ("Contains no health values, no identifiers
  and no times finer than a day.", `DiagnosticsReportBuilder.swift:30`) and the policy ("contains no health values, account IDs or
  tokens") are literally true but could mislead. Two options: (a) make the wording accurate, for example "It contains no health
  readings and no identifiers. It does count the alerts and summaries sent each month." in the report, the three policy copies and
  `support.html:67`; or (b) leave the acute counts out of the public build's report and keep them for TestFlight. Recommended:
  (a), since TestFlight is where PR-3 needs them and the person sees the full report before sending.
- **Delete All Data** already implements erasure on the device (Article 17): store rows and SwiftData's change history
  (`VitalsStore+Purge.swift`), the App Group, exported files, pending notifications, the Live Activity and background requests
  (`ErasureStep`), with keychain leftovers cleared on reinstall. For support mail, delete on request and after the stated
  retention period.

### 5.4 What depends on the controller question and on where Roger is

- **EU representative (Article 27).** Required for a controller outside the EU that offers services to people in the EU
  (Article 3(2)(a)), unless processing "is occasional, does not include, on a large scale, processing of special categories of
  data" (27(2)(a)). Under Reading A only support mail is left, and the exemption is likely to fit. Under Reading B, on-device
  health processing for every EU user is hardly occasional. This is the item for counsel, once Roger's country is known.
- **Records (Article 30).** The small-organisation exemption (30(5)) does not apply when processing "includes special categories of
  data". A one-page record is cheap.
- **Impact assessment and data protection officer** (Articles 35(3)(b), 37(1)(c)) turn on "large scale" processing of health data.
  Under Reading B they may apply; a short impact assessment would also serve App Review and users.
- **ePrivacy Directive Article 5(3).** Reading Health data stored on the phone is allowed "as strictly necessary in order for the
  provider of an information society service explicitly requested by the subscriber or user to provide the service", and the
  person grants each Health permission besides. The EDPB's paras 52–53 suggest the developer gains no access at all.
- **Apple's label.** "Data Not Collected" uses Apple's definition of collection; it does not answer the GDPR questions above.
- **Children.** The app is rated 9+. If consent were the legal basis and Roger the controller, Article 8 would require parental
  consent below 16 (or the Member State's lower age). A product question for Roger: whether Longroad should say it is meant for
  adults (body age and the engines assume adults).

## 6. App Store obligations specific to the EU

### 6.1 Digital Services Act trader status

- **Law.** DSA (Regulation (EU) 2022/2065) Article 30(1): an online platform allowing distance contracts must obtain from each
  trader "the name, address, telephone number and email address", an identification document, payment account details, any trade
  register entry and "a self-certification by the trader committing to only offer products or services that comply with the
  applicable rules of Union law". A "trader" acts "for purposes relating to his or her trade, business, craft or profession"
  (Article 3(f)).
- **Who declares (Apple, "Manage European Union Digital Services Act trader requirements").** "You must assess whether you're a
  trader for EU law purposes." "Even if you don't distribute apps in the EU, you'll still need to declare a trader status." Factors
  include "whether you make revenue as a result of your app, for example if your app includes In-App Purchases". Longroad sells a
  one-time unlock, so in our reading Roger is a trader, and the release plan records that he declared as one.
- **What is shown.** "Once verified, Apple will publish this information on your App Store product page when your app is
  distributed in any of the 27 territories of the EU." Individuals enter "Address or P.O. Box", phone and email; organisations
  show the D-U-N-S address. Email and phone are verified by two-factor codes; the address by a current document, and a P.O. box by
  proof of association.
- **Without it.** Apple Developer News, 16 January 2025: "Starting February 17, 2025 ... apps without trader status will be
  removed from the App Store in the European Union until trader status is provided and verified, if necessary." A non-trader's
  EU customers "will be informed that consumer rights stemming from applicable consumer protection laws won't apply".
- **Where.** Account level: Business → Agreements → Compliance → Digital Services Act. App level: App Information → App Store
  Regulations and Permits → Digital Services Act.

### 6.2 Regulated medical device status

- Apple Developer News, 26 March 2026: apps distributed in the EEA, UK or US whose "primary or secondary category is Health &
  Fitness or Medical", or that are marked as having frequent Medical or Treatment Information, must give a status. "Starting today,
  this status is required for new apps"; existing apps by "early 2027". "If your app is not a regulated medical device, you can
  select No."
- Apple's help page lists how to know you are one: FDA clearance or listing, "a CE mark by an EU-based notified body", a UKCA mark,
  or self-certification under the MDR or MDD. Longroad has none, so **No**, which holds only while sections 2.2 and 2.3 hold.

### 6.3 Age rating

Apple's age-rating reference has no EU-specific values. "Health or Wellness Topics" ("self-care or lifestyle recommendations")
gives 9+. "Medical or Treatment Information" ("diagnoses or guidance around the management of medical conditions or health and
wellness") gives 13+ when infrequent and 16+ when frequent, and "frequent" alone triggers the medical device declaration. With
the blood-pressure push gone, "None" is defensible and the release doc's 9+ stands.

### 6.4 Other EU-specific items

- **Labels and Markings URL** (optional; Apple: "to display labels or markings required by European Union law"). Point it at the
  support page if that page carries the manufacturer details of section 7.3.
- **Storefronts:** the 27 EU countries, chosen explicitly (release doc, item 12).
- **Prices:** the store text no longer names a dollar price (fixed on 31 October 2026); the App Store shows local prices.
- Nothing else EU-only was found on the Apple pages read. Alternative distribution under the Digital Markets Act is optional.

## 7. Other EU launch obligations

### 7.1 Cyber Resilience Act (Regulation (EU) 2024/2847): applies now, in part

- **Scope.** "Products with digital elements made available on the market, the intended purpose or reasonably foreseeable use of
  which includes a direct or indirect logical or physical data connection to a device or network" (Article 2(1)). A "product with
  digital elements" is "a software or hardware product" (Article 3(1)); making available means supply "in the course of a
  commercial activity, whether in return for payment or free of charge". In our reading an iPhone app with an in-app purchase
  that reads Apple Watch data through HealthKit fits (the Commission's CRA FAQ was not read, section 9). Medical devices under the MDR are excluded (Article 2(2)(a)), which Longroad is not.
- **From 11 September 2026: reporting** (Article 71(2), Article 14). The manufacturer notifies "any actively exploited
  vulnerability" and severe incidents through ENISA's Single Reporting Platform: an early warning within 24 hours, a notification
  within 72 hours, a final report within 14 days of a fix (14(2)). Article 69(3) applies this to products placed on the market
  before 11 December 2027 too. ENISA's FAQ confirms the platform "has become operational on 11 September 2026".
- **From 11 December 2027: everything else** (Article 71(2)) for products placed on the market from then, or substantially
  modified after it (69(2)): the essential cybersecurity requirements (Annex I), a risk assessment (13(2)), vulnerability handling
  over a support period of "at least five years" (13(8)), technical documentation, an EU declaration of conformity by internal
  control (module A, Annex VIII) and the CE marking, which for software goes on the declaration "or on the website accompanying the
  software product" (Article 30(1)). An EU authorised representative is optional ("may", Article 18(1)).
- **Now:** a one-page procedure (what counts as actively exploited, who reports, the 24/72-hour clocks) and a security contact on
  the support page. **In 2027:** plan the December 2027 work with the Xcode 27 move; the app's small attack surface (no server, no
  third-party code, encrypted backups) makes it modest.

### 7.2 Product Liability Directive (Directive (EU) 2024/2853)

"'Product' means all movables ... it includes ... software" (Article 4(1)). It applies "to products placed on the market or put
into service after 9 December 2026" (Article 2(1)), so an EU launch after that date falls under it. Compensable damage includes
"death or personal injury, including medically recognised damage to psychological health" and "destruction or corruption of data
that are not used for professional purposes" (Article 6(1)). For a manufacturer outside the EU, the importer, the authorised
representative or the fulfilment service provider is also liable (Article 8(1)(c)). Nothing to file; but data loss counts as
damage, so the backup and restore robustness work (docs/history/progress-before-2026-11-06.md, 29 October 2026) is also liability work. Presentation counts too: "the
presentation and the characteristics of the product, including its labelling" (Article 7(2)(a)).

### 7.3 General Product Safety Regulation (Regulation (EU) 2023/988)

- It has applied since 13 December 2024 (Article 52). Its "product" is "any item ... intended for consumers" (Article 3(1)); the
  text never names stand-alone software, unlike the PLD. Law-firm reports say the Commission's GPSR Q&A treats consumer stand-alone
  software, including apps, as in scope. The Q&A itself could not be retrieved (section 9). Recital 23 asks safety assessments to
  include "the risk to mental health" of digitally connected products.
- If apps are in scope: the manufacturer's name and "the postal and electronic address at which they can be contacted" must be
  shown with an online offer (Article 19(a)); a manufacturer outside the EU needs an EU "responsible person" (Article 16(1)) named
  on the offer (19(b)); accidents causing death or serious adverse effects on health are notified through the Safety Business
  Gateway (Article 20).
- **Low-cost course:** put Roger's name, postal and email address on the support page and use it as the Labels and Markings URL.
  The responsible-person question goes with the GDPR representative question to counsel, if Roger is outside the EU.

### 7.4 European Accessibility Act (Directive (EU) 2019/882): not applicable

The act covers listed products (computers and operating systems, terminals, e-readers, Article 2(1)) and services (electronic
communications, audiovisual access, passenger transport, consumer banking, e-books and "e-commerce services", Article 2(2)),
provided to consumers after 28 June 2025. A wellness app is none of these. Its in-app purchase uses Apple's StoreKit sheet, and
even if the paywall counted as an "e-commerce service" (Article 3(30)), "Microenterprises providing services shall be exempt"
(Article 4(5); fewer than 10 staff and at most EUR 2 million turnover, Article 3(23)). Accessibility stays good practice
(VoiceOver is in the field-validation list), and AI Act Article 50(5) asks for it if FM-1 ever ships.

### 7.5 Consumer law for the paid build

- **Trader contract.** Declaring trader status means EU consumer law governs the unlock (Apple: otherwise consumers are told those
  rights "won't apply").
- **Pre-contract information** (Consumer Rights Directive 2011/83/EU, Article 6(1)(r) and (s)): "the functionality ... of digital
  content" and "any relevant interoperability of digital content with hardware and software". The description says "Made for Apple
  Watch. Wear it to sleep and Longroad reads ..."; make the requirement explicit near the top: "Requires an Apple Watch worn to
  sleep."
- **Withdrawal.** Article 16(m) removes the 14-day withdrawal right for digital content once performance has begun with the
  consumer's "prior express consent and his acknowledgment that he thereby loses his right of withdrawal" (original text; amended
  by Directive (EU) 2019/2161, not read). For App Store purchases Apple runs the purchase flow; how Apple handles the EU
  withdrawal step was not verified.
- **Conformity of the unlock** (Digital Content Directive (EU) 2019/770): updates "including security updates, that are necessary to
  keep the digital content ... in conformity" for "the period of time that the consumer may reasonably expect" (Article 8(2)(b)),
  with liability for at least two years from supply where national law sets a period (Article 11(2)). "Every feature, for good"
  and "Not a subscription" set that expectation: plan to keep the app working on new iOS versions, and give an honest notice if it
  is ever discontinued.
- **"Free" claims** (Unfair Commercial Practices Directive 2005/29/EC, Annex I point 20: "Describing a product as 'gratis', 'free',
  'without charge' or similar if the consumer has to pay anything other than the unavoidable cost"). "Free to download, with a
  14-day free trial ... After the trial, a one-time purchase unlocks Longroad" is accurate as long as onboarding and the paywall
  keep stating what stops when the trial ends.

### 7.6 Data Act (Regulation (EU) 2023/2854): not applicable

It has applied since 12 September 2025 (Article 50) to "connected products" and "related services". A related service is
software "connected with the product at the time of the purchase ... in such a way that its absence would prevent the connected
product from performing one or more of its functions, or which is subsequently connected to the product by the manufacturer or a
third party to add to, update or adapt the functions of the connected product" (Article 2(6)). Longroad reads Apple Watch data
through HealthKit and adds nothing to the Watch's own functions.

## 8. Checklist mapped to the repository

Line numbers are on `154e6d8c`. "Before EU" means before the EU storefronts open. Nothing here has been changed.

| # | Action | Where | Who | When | Source |
|---|---|---|---|---|---|
| 1 | Remove the blood-pressure push | `Sources/AppCore/Notifications/NotificationCopy.swift:100–107` (`notification.bloodPressure.title` / `.body`), `NotificationCoordinator.swift:273` (`promptBloodPressureCheck`), spec 6.3 | Roger (decision 12), then code | Before EU | MDR Art. 1(4), 2(2); C-329/16; audit F1 |
| 2 | Stop reading hypertension notifications into body age | `Sources/HealthKitSource/HealthKitQuerying.swift:335–340`, `Sources/Ingestion/Age/AgeInputsBuilder.swift:182, 276`, `Sources/AgeEngine/AgeIntervalPropagator.swift:47`, `AgeParameters.swift:51`; purpose string in `App/InfoPlist.xcstrings`; `PrivacyPolicyContent.swift:48`, `docs/privacy-policy.md:28` and `:96`, `docs/privacy-site/index.html:30`; `MethodsContent.swift:124` | Roger, then AgeEngine bump | Before EU (recommended) | Section 2.3; research owner rule; audit open question 3 |
| 3 | Leave cuff blood pressure out of body age for 1.0, or relabel it without "Adds years" | `detail.bodyAge.metric.systolicBP`, `detail.bodyAge.effect.addsYears` / `.helps` (`Shared/Localizable.xcstrings`); `MethodsContent.swift:78, 124`; AgeEngine | Roger, then AgeEngine bump if removed | Before EU (recommended) | MDCG 2019-11 §4.2.1, §3.2; audit F6 |
| 4 | One push per red cluster | `Sources/AppCore/Notifications/AcutePushPolicy.swift` (escalation window), `AppCoreConstants+Notification.swift`; spec 7.1 and 11 | Roger (decision 12), then AppCore | Before EU (recommended) | Section 2.3; audit F3 |
| 5 | Name the secondary channel that moved | `NotificationCopy.swift:70–73` (`notification.acute.change`), `NotificationFacts`, `App/Screens/NotificationLandingCard.swift` | Roger (decision 12), then AppCore | Before EU (recommended) | Audit F4 |
| 6 | Replace "short-lived immune response" | `NotificationCopy.swift:92–97` and the `TRANSIENT_IMMUNE` label name | Roger, then copy | Before EU (recommended) | Audit F5; section 2.2 |
| 7 | Remove detector language from Methods | `MethodsContent.swift:264` ("false alarm ... meaningless alerts"), `:278` ("misses something") | Roger, then copy | Before EU (recommended) | Section 2.2; audit F17 |
| 8 | Add the intended-purpose statement | Store description, last paragraph (`docs/release/app-store-submission.md:96`); review notes (`:161`); `MethodsContent.swift:25` section (also shown on onboarding's last page and, through `ReportCopy+Export.swift:12`, in the export); `docs/privacy-site/support.html:72`; the policy's "Health Information" section | Roger, then copy | Before EU (recommended) | MDR Art. 2(1), 2(12); MDCG 2019-11 §3 |
| 9 | Body age: "doesn't predict how long you will live or your risk of any disease" | `MethodsContent.swift:66` / `:78` (body age paragraphs) | Roger, then copy | Before EU (recommended) | Section 2.3 |
| 10 | Accurate diagnostics wording | `Sources/AppCore/Diagnostics/DiagnosticsReportBuilder.swift:30`; `PrivacyPolicyContent.swift:85`; `docs/privacy-policy.md:48`; `docs/privacy-site/index.html:40`; `docs/privacy-site/support.html:67` | Roger, then copy (`PrivacyPolicyContentTests`) | Before EU | GDPR Art. 4(15); section 5.3 |
| 11 | Privacy policy: controller identity and contact, legal bases, rights, complaint, support-mail retention | New section in `PrivacyPolicyContent.swift`, `docs/privacy-policy.md`, `docs/privacy-site/index.html` (republished to `Roger1of1/longroad-privacy`) | Roger supplies details; then copy | **Before EU** | GDPR Art. 13; section 5.2 |
| 12 | Decide establishment, EU representative and GPSR responsible person | Not in the repository; record the answer in `docs/release/app-store-submission.md` section 1 | Roger, with counsel | **Before EU** | GDPR Art. 27; GPSR Art. 16; PLD Art. 8(1)(c) |
| 13 | App Store Connect: DSA trader confirmed; medical device status No; age rating; EU storefronts; optional Labels and Markings URL | `docs/release/app-store-submission.md` section 1 (rows at lines 25–29) and section 8, item 10 | Roger | **Before EU** | Section 6 |
| 14 | State the Apple Watch requirement plainly | Store description, "HOW IT WORKS" (`docs/release/app-store-submission.md:73`) | Roger, then copy | Before EU (recommended) | CRD Art. 6(1)(r), (s) |
| 15 | CRA reporting procedure and a security contact | New short section in `docs/release/app-store-submission.md`; a security line on `docs/privacy-site/support.html` | Claude drafts, Roger approves | Before EU (applies since 11 Sep 2026) | CRA Art. 14, 69(3), 71(2) |
| 16 | Manufacturer name, postal and email address on the support page | `docs/privacy-site/support.html` (email placeholders already there) | Roger | Before EU (recommended) | GPSR Art. 19(a); DSA trader info |
| 17 | Retitle the latent doctor export; no blood-oxygen trend | `Sources/Insights/Report/ReportCopy+Export.swift:65`; `ReportCopy+Digest.swift` | Roger, then copy | Before it ships | MDCG 2019-11 Annex I(b); audit F16 |
| 18 | FM-1 design: Article 50(2) marking, visible line, word list on model output | Research FM-1 (`2026-11-01-backend-and-prediction-research.md`, row 48) | Claude, when FM-1 is planned | Before FM-1 ships | AI Act Art. 50, 111(4), 113 |
| 19 | Add four rules to the audit's draft CONTRIBUTING checklist: never present an output as predicting lifespan, death or disease risk; never mark a blood-pressure value good or bad; never state a detection rate; never show a fertile window or claim EHR interoperability | `docs/research/2026-11-01-wellness-wording-audit.md` section 6 (draft, not applied) | Roger adopts | With the PR-2 checklist | Sections 2.3, 4 |
| 20 | Keep "infection-cluster detection" internal | Spec 7.1, `docs/replay-results.md`; never in store text, review notes, Methods or marketing | Everyone | Ongoing | MDR Art. 2(12); section 2.2 |
| 21 | CRA full obligations for versions from 11 December 2027 | A 2027 plan alongside `docs/release/xcode27-upgrade-and-energy.md` | Claude drafts | During 2027 | CRA Art. 13, 30, 69(2), 71 |

## 9. Claims not verified from a primary source

1. **Commission guidelines on AI Act Article 50.** Announced in IP/26/1328; secondary sources call them C(2026) 5054 of 20 July
   2026. Not read.
2. **The Commission's GPSR Q&A on stand-alone software.** The Safety Gate PDF link returned an HTML page; the "apps are in scope"
   position comes from law-firm summaries only.
3. **The Commission's CRA implementation FAQ** (scope for mobile apps; when an app update is a "substantial modification"). Only
   ENISA's FAQ, which cites it, was read.
4. **Whether Regulation (EU) 2019/1020 Article 4** requires an EU-established economic operator for CRA products. Not checked.
5. **The regulatory status of Apple Watch hypertension notifications.** Press reports say the FDA cleared the feature in
   September 2025 and Apple obtained EU authorisation; Apple's, the FDA's and the EU's own pages were not checked.
6. **How Apple handles the EU withdrawal right for in-app purchases** (Apple Media Services Terms) and whether Apple acts as agent
   or commissionaire for EU sales (Developer Program License Agreement, Schedule 2). Not read.
7. **National language rules** for consumer apps offered only in English (for example France's) and other national rules on
   wellness apps (EHDS Recital 50). Not researched.
8. **The consolidated MDR.** The original Official Journal text (2017) was read. To our knowledge the later amending acts
   (2020/561, 2023/607, 2024/1860) change transitional dates and Eudamed, not Recital 19, Article 2 or Rule 11; not checked
   against the consolidated text.
9. **The amended Consumer Rights Directive.** Article 6(1)(r)–(s) and 16(m) were read in the 2011 text; Directive (EU) 2019/2161's
   amendments were not.
10. **MDCG 2021-24 rev.1** (classification, April 2026) is listed on the MDCG page but was not read.
11. **Facts about Roger:** his country of establishment, whether his developer account is individual or organisation, and whether
    the EU trader verification is complete (the release plan records his report; App Store Connect was not checked).
12. **Supervisory-authority positions** on developers of purely on-device apps as controllers: none found; C-683/21 is the
    nearest authority, and its facts (an app that sent data to servers) differ.
13. **The Digital Fairness Act** (announced consumer-law reform covering in-app design): status not checked.

## 10. Sources

EU legislation (Official Journal, read through the Publications Office's Cellar by CELEX number):
- Regulation (EU) 2017/745 on medical devices, OJ L 117, 5.5.2017 (CELEX 32017R0745): Recital 19; Articles 1(4), 2(1), 2(2),
  2(12), 11, 15, 31, 52, 61; Annex VIII, Rule 11.
- Regulation (EU) 2024/1689 (AI Act), OJ L, 12.7.2024 (32024R1689): Recitals 12, 18, 132–133; Articles 2(10), 3(1), 3(3), 3(4),
  3(39), 4, 6, 50, 113.
- Regulation (EU) 2026/1744 of 8 July 2026 (Digital Omnibus on AI), OJ L, 24.7.2026 (32026R1744): new Article 4; Article 111(4);
  Article 113 third paragraph, points (a) and (c).
- Regulation (EU) 2025/327 (European Health Data Space), OJ L, 5.3.2025 (32025R0327): Recitals 49–51; Articles 2(2)(a), (c),
  (k), (t), (ab); 47, 48, 49, 50, 51, 105.
- Regulation (EU) 2016/679 (GDPR) (32016R0679): Recital 18; Articles 2(2)(c), 3(2), 4(7), 4(15), 8, 9(2)(a), 13, 17, 20, 27, 30,
  35, 37.
- Directive 2002/58/EC (ePrivacy), consolidated 19.12.2009 (02002L0058-20091219): Article 5(3).
- Regulation (EU) 2022/2065 (Digital Services Act) (32022R2065): Articles 3(f), 30.
- Regulation (EU) 2024/2847 (Cyber Resilience Act), OJ L, 20.11.2024 (32024R2847): Articles 2, 3, 13, 14, 18, 30, 69, 71.
- Directive (EU) 2024/2853 (Product Liability) (32024L2853): Articles 2, 4, 6, 7, 8.
- Regulation (EU) 2023/988 (General Product Safety) (32023R0988): Recital 23; Articles 3, 16, 19, 20, 52.
- Directive (EU) 2019/882 (European Accessibility Act) (32019L0882): Recital 42; Articles 2, 3(23), 3(30), 4(5).
- Directive 2011/83/EU (Consumer Rights) (32011L0083): Articles 6(1)(r)–(s), 16(m).
- Directive (EU) 2019/770 (Digital Content) (32019L0770): Articles 8(2), 11(2).
- Directive 2005/29/EC (Unfair Commercial Practices) (32005L0029): Annex I, points 17 and 20.
- Regulation (EU) 2023/2854 (Data Act) (32023R2854): Articles 2(5), 2(6), 50.

Court of Justice (Cellar): C-219/11 *Brain Products*, 22 November 2012 (ECLI:EU:C:2012:742), paras 30–31 and ruling;
C-329/16 *Snitem and Philips France*, 7 December 2017, ruling; C-683/21 *Nacionalinis visuomenės sveikatos centras*, 5 December
2023, ruling points 1–3.

Commission, MDCG and EDPB:
- MDCG 2019-11 rev.1, *Guidance on Qualification and Classification of Software in Regulation (EU) 2017/745 – MDR and Regulation
  (EU) 2017/746 – IVDR*, October 2019, rev.1 June 2025:
  https://health.ec.europa.eu/document/download/b45335c5-1679-4c71-a91c-fc7a4d37f12b_en?filename=mdcg_2019_11_en.pdf
- *Manual on borderline and classification for medical devices under Regulation (EU) 2017/745 and Regulation (EU) 2017/746*,
  version 5, April 2026:
  https://health.ec.europa.eu/document/download/71a87df8-5ca1-4555-b453-b65bdf8de909_en?filename=md_borderline_manual_en.pdf
- MDCG 2025-4, *Guidance on the safe making available of medical device software (MDSW) apps on online platforms*, June 2025:
  https://health.ec.europa.eu/document/download/ec9b0f40-7f82-43a7-b833-ebd45b772eae_en?filename=mdcg_2025-4_en.pdf
- MDCG 2025-6 / AIB 2025-1, *Interplay between the MDR & IVDR and the AI Act*, June 2025:
  https://health.ec.europa.eu/document/download/b78a17d7-e3cd-4943-851d-e02a2f22bbb4_en?filename=mdcg_2025-6_en.pdf
  (consulted; it concerns medical-device AI, so it applies only if a function qualified).
- MDCG guidance index: https://health.ec.europa.eu/medical-devices-sector/new-regulations/guidance-mdcg-endorsed-documents-and-other-guidance_en
- Commission Guidelines on the definition of an AI system, C(2025) 5053 final, 29 July 2025:
  https://ec.europa.eu/newsroom/dae/redirection/document/112455
- Commission press release IP/26/1328, 10 June 2026, Code of Practice on marking and labelling AI-generated content:
  https://ec.europa.eu/commission/presscorner/detail/en/ip_26_1328
- ENISA, Single Reporting Platform FAQ:
  https://www.enisa.europa.eu/topics/product-security/vulnerability-services/eu-incident-response-and-cyber-crisis-management/single-reporting-platform-srp/frequently-asked-questions
- EDPB Guidelines 07/2020 on the concepts of controller and processor in the GDPR, version 2.1 (adopted 7 July 2021, corrected
  20 September 2022), para 45:
  https://www.edpb.europa.eu/system/files/2023-10/EDPB_guidelines_202007_controllerprocessor_final_en.pdf
- EDPB Guidelines 2/2023 on Technical Scope of Art. 5(3) of ePrivacy Directive, version 2.0, 7 October 2024, paras 32–33, 52–53:
  https://www.edpb.europa.eu/system/files/2024-10/edpb_guidelines_202302_technical_scope_art_53_eprivacydirective_v2_en_0.pdf

Apple (developer.apple.com, read 1 November 2026):
- Manage European Union Digital Services Act trader requirements:
  https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/
- Apple Developer News, "Apps without trader status will be removed from the App Store in the EU", 16 January 2025:
  https://developer.apple.com/news/?id=einwn76m
- Declare regulated medical device status:
  https://developer.apple.com/help/app-store-connect/manage-app-information/declare-regulated-medical-device-status/
- Apple Developer News, "Update on regulated medical device apps in the European Economic Area, United Kingdom, and United
  States", 26 March 2026: https://developer.apple.com/news/?id=nyqbfz1y
- Age ratings values and definitions:
  https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/
