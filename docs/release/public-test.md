# A public test link: the hand-over

**The owner said yes on 25 December 2026, about 11:14 Seattle: a public TestFlight link, at most 200 people to begin with, on an iPhone with iOS 26 or later.** Nothing here has been done yet:
no upload, no group, no link. Uploads and App Store Connect belong to the main line; this page gives it the steps, the texts and the limits. Written on 25 December 2026 (UTC; the evening of
24 December in Seattle), before the yes.

Apple's facts were read on Apple's own pages that day and are marked "Apple". What could not be read there says "not verified".

## What was asked and answered

**May strangers install the test build through a public TestFlight link?** Yes: for at most 200 people to begin with, so that every piece of feedback can be read. What goes with it:

- Anyone with the link can join, and anyone can pass it on (Apple). The limit and the off switch are the only gates.
- You see no names. People from a public link show as "Anonymous", with their device, iOS version, sessions, crashes and feedback (Apple).
- Apple reviews the first build before anyone can join. No build with the walking widget has been in front of App Review yet.
- It costs nothing, and the link can be switched off at any time (Apple).

If the link ever has to go: invite people one by one by e-mail, or leave the link out. The shot list's end card then drops its link line, and the posts of the
[launch kit](launch-kit.md) end with "Message me for an invitation".

## Before the upload

- [x] The owner said yes, and this page's first lines were changed to say so.
- [ ] D-UI-25 to D-UI-33 are merged, and the build is the commit the Mac round checked.
- [ ] The texts below were read beside that build. The words they quote from the screens were looked up in the app's own texts on 26 December 2026 and may still
      change.
- [ ] It is the Beta, made for people outside the team: `tools/testflight-upload.sh --external` (the default scheme is Longroad Beta). By hand in the Organizer: leave
      "TestFlight Internal Only" unticked. **A build uploaded as internal only can never go to an outside group** (Apple), and every upload on record since 1446.2 was one.
- [ ] Its number is above the last row of [builds.md](builds.md) (2258.2 when this was written), and it gets a row of its own.
- [ ] An internal group exists. Apple asks for one before the first outside group. `myself` and `team` do ([builds.md](builds.md), 1567.2).
- [x] The privacy policy fits a test build (below): the app's text, and since 25 December 2026, 17:04, the hosted page (`Roger1of1/longroad-privacy`, `aa8b602`). The live
      page <https://roger1of1.github.io/longroad-privacy/> was opened on 28 December: it says December 25, 2026 and has the section "Test Versions".
- [x] The open point on one image service's terms is closed ([progress.md](../progress.md), "Owner to-dos", item 17): the two pages were read on 28 December 2026, and nothing in them
      speaks against it ([PROVENANCE.md](../../Widget/DrawnFigure/PROVENANCE.md), "The services' terms"). A public link is the first time strangers get those drawings.
- [ ] A build without the moving widget can be made within a day, in case App Review refuses it (below): `LONGROAD_STILL_WIDGET`, four steps in [widget-animation.md](../handoffs/widget-animation.md). The switch in Settings is the person's own.

## Texts to paste

### Beta App Description

TestFlight > Test Information. Apple requires it for outside testers. A length limit is not verified; the English text has 1,358 characters.

> Longroad draws one picture of how your body is doing today, from what your Apple Watch records while you sleep.
>
> The hill is your recovery over the last 7 nights. The sky is your energy now. The person is you after last night. Tap any of them and it tells you why.
>
> There is a widget, too: the person lives on your Home Screen, and answers when you tap.
>
> WHAT YOU NEED
> - An iPhone with iOS 26 or later
> - An Apple Watch that you wear to sleep
>
> HOW IT STARTS
> You first see a sample day. Tap the road, the sky or the person to see what it means. Then let Longroad read your data in Apple Health. If your watch recorded last night, your own picture comes the same day. If not, it comes after your first night with the watch. Longroad learns your usual in about four weeks.
>
> THIS TEST
> It is free, with nothing to buy. Things may change or break. A test build works for up to 90 days; TestFlight brings the next one.
>
> YOUR DATA
> Longroad has no account and no server. What it reads in Apple Health stays on your iPhone. TestFlight, which is Apple's, shows the developer your iPhone model and iOS version, when you installed the app and how often you open it, crash reports, and the feedback you send. A screenshot shows your readings, so look at it before you send it.
>
> For general wellness only. Not a medical device. Talk with your doctor about medical decisions.

Chinese (optional; choose Simplified Chinese as a second language there):

> 戴着 Apple Watch 睡觉，Longroad 每天画一幅画，让你看懂今天的身体。
>
> 山坡是最近 7 晚的恢复，天空是现在的精力，小人是昨晚之后的你。点一下，它会说原因。
>
> 还有一个小组件：小人住在你的主屏幕上。点点他，他会回应你。
>
> 需要：iOS 26 或更新的 iPhone，睡觉时戴的 Apple Watch。
>
> 第一屏是示例，点一点路、天空或小人，就知道它在说什么。允许 Longroad 读取「健康」里的数据后，昨晚有记录，当天就有你自己的画；没有的话，戴着表睡一晚就有。大约四周后，它就知道你平常什么样。
>
> 测试版免费，没有要买的东西，可能会改，也可能出错。没有账号，也没有服务器，读到的健康数据只留在你的 iPhone 上。Apple 的 TestFlight 会给开发者看你的 iPhone 型号和 iOS 版本、安装日期、打开次数、崩溃报告和你发的反馈；截图里有你的读数，发之前看一眼。
>
> 仅供健康参考，非医疗器械；医疗决定请咨询医生。

### The other fields of Test Information

| Field | What to enter |
|---|---|
| Feedback Email | `<an address made for this test: the owner fills it in>`. Testers write to it from TestFlight, and answers to invitations go there (Apple). Not a private one |
| Privacy Policy URL | the hosted policy, `AppCoreConstants.Links.privacyPolicy`. Apple recommends one for apps that read personal data |
| Marketing URL | leave empty |
| App Information (screenshots, category) | nothing to choose yet: Apple takes them from an approved App Store version, and there is none |

### What to Test

Asked for with each build. A length limit is not verified (an old forum post says 4,000 characters); this has 1,283.

> Please open the app before you read on. Then tell me in one sentence: what does the picture say?
>
> 1. The first minute. Tap the road, the sky and the person, then "Use my data". Was there a step you didn't understand?
> 2. Your own picture. Tap the same three again. Is there a page you don't understand, or don't believe?
> 3. Details (the small page at the upper right, or swipe up), then Body age. Is it clear where the number comes from?
> 4. The widget. Touch and hold the Home Screen, tap Edit, then Add Widget, and search for Longroad. Choose Hillside Walker. Tap the person: three pencil strokes appear overhead at once, and a moment later the person looks at you and does something. How many seconds does it take? Tap a few times in a row, and look again in the evening and at night. Does anything flicker, jump or go blank?
> 5. After a few days, look at Settings > Battery. Is Longroad near the top?
>
> Something wrong or confusing? Take a screenshot and send it with a sentence through TestFlight. It shows your readings, so look at it first.
>
> The widget has no words, and a tap beside the person opens the app. The person walks by day also while you sit, sits down at 8 PM and sleeps at night; a kid stays up. With Reduce Motion on the person stands still, and a tap opens the app. All of that is as intended.

Chinese (optional):

> 先打开 app，再往下看。用一句话告诉我：这幅画在说什么？
>
> 1. 第一分钟：点路、天空和小人，再点「用我的数据」。哪一步没看懂？
> 2. 你自己的画：再点这三样。哪一页看不懂，或者你不信？
> 3. 「详细数据」（点右上角那张小纸，或往上划）里的身体年龄：看得出这个数怎么来的吗？
> 4. 小组件：长按主屏幕 → 编辑 → 添加小组件 → 搜 Longroad → 选「山坡小人」。点点小人：头上马上出现三道铅笔线，过一会儿他会动一下。要等几秒？连着多点几下，晚上和夜里也看看他。有没有闪、跳、空白？
> 5. 用几天后，看看电池里 Longroad 排第几。
>
> 哪里不对，截个屏，写一句话，用 TestFlight 发给我。截图里有你的读数，发之前看一眼。
>
> 这些是正常的：小组件上没有字；点他旁边会打开 app；白天你坐着，他也在走；晚上八点他坐下，夜里睡觉（画成小孩时不睡）。

### Beta App Review information

- **Contact:** first name, last name, phone, e-mail. The owner types them into App Store Connect. Never in the repository.
- **Sign-in required:** off. There is no account.
- **Review notes** (at most 4,000 characters, Apple). Fill in the device line, then paste:

> Longroad is a general wellness app for iPhone. It turns the sleep and overnight readings of an Apple Watch worn to sleep into one picture of how the user is doing today. This is a free test version of an app planned for the App Store. It has no purchases, no account, no sign-in and no server. Everything is calculated and stored on the iPhone. Access to Apple Health is read-only.
>
> TO REVIEW IT WITHOUT AN APPLE WATCH OR HEALTH DATA
> 1. The app opens on a sample day, marked "Sample day". Tap the road, the sky or the person: a page says what it means.
> 2. Tap "Look around first". It asks for no permission. The page icon at the upper right opens Details, with sample readings and a page behind each. The settings icon there leads to Settings > "How it works" with three sample days: tap Rested, Usual or Worn out, and the picture changes.
> 3. "Use my data" asks for Apple Health. With no nights recorded by an Apple Watch, the app stays on the sample and says what it needs.
>
> WHAT THE PICTURE SHOWS
> - The hill: recovery over the last 7 nights, from heart readings during sleep, against the user's own usual. Downhill is good, flat is normal, uphill is low.
> - The sky: an estimate of energy now, from sleep and the time of day. Clear, clouds or rain.
> - The person: the user after last night. A kid after a better night than usual, an old person after a rougher one. A tap gives the reason, such as less sleep than usual.
> - Body age (Details > Body age): a weekly wellness estimate, one number from our own formula. It compares cardio fitness, sleeping heart rate, how regular sleep is and, from age 50, walking speed with typical people of the same age and sex. The page shows what makes it younger or older, and says that it doesn't predict how long someone will live or show whether someone has a health condition.
> - Methods (Settings > About) gives the data, the formulas, the sources and how far off the estimates may be.
>
> OTHER FEATURES
> - Focus session ("Focus timer", the last row of Details): work or reading with walk breaks, also as a Live Activity. The first stretch has the day's own length, 25 to 50 minutes. After it a built-in personal experiment varies the breaks (5 or 10 minutes) and the later stretches (25 or 50 minutes); Settings turns it off.
> - "How do you feel?" (the pencil at the foot of Home): one touch on a face keeps the answer on the device.
> - Widgets: a moving picture for the Home Screen ("Hillside Walker", small and medium) and still ones for the Lock Screen. The Home Screen widget is the picture without words; VoiceOver says the day in words. The person walks by day and sits by the road in the evening and at night. A tap on the person is answered there: the person looks up at once, with three pencil strokes overhead, then does something small, such as a wave or a laugh. A tap beside the person opens the app.
> - How that widget moves: SwiftUI timer text, with fonts in the app that hold the drawn frames; the tap is a Toggle with an App Intent. Public API only. It stands still with Reduce Motion and on the Always-On display, and "Moving widget" in Settings stops it; a tap then opens the app.
> - Notifications, all local: rare strain alerts, a weekly summary on Sunday evening, a nudge to walk during focus.
> - Settings > Your data: encrypted backup export and import, a diagnostics report the user sees in full before sharing it, Delete all data.
>
> Tested on: <iPhone model, iOS version; Apple Watch model, watchOS version>.
>
> Longroad is not a medical device. It does not diagnose, treat or prevent any condition. The app says: "For general wellness only. Not a medical device. Talk with your doctor about medical decisions."

## The steps in App Store Connect

Role: Account Holder, Admin or App Manager (Apple). Names in quotation marks are Apple's.

1. Upload the build and wait until it is processed. No export question comes up: `ITSAppUsesNonExemptEncryption` is `NO` in both of the app's Info files.
2. Apps > Longroad > "TestFlight". In the sidebar, under "Additional", open "Test Information" and paste the texts above. This can be done before any build is there.
3. Click the add button (+) next to "External Testing". Name the group "Public test". Keep it apart from the [pilot](../plans/2026-11-03-testflight-pilot.md)'s group: those testers agree to
   share a backup, these do not.
4. In the group, "Add Builds": choose the version and the build, then fill in "What to Test". Tick "Automatically notify testers"; without it, an approved build waits until
   somebody sends it out by hand.
5. "Submit Review". People with the Admin role get an e-mail when it is approved. A refusal and its reasons are under "App Review" in the sidebar.
6. After the approval, in the group's testers tab: "Create Public Link" > "Filter by Criteria". Set "Tester Limit" to 200. Then "Next", "Add Criteria": iPhone, "Newer than or equal to"
   iOS 26.0. "Confirm", and copy the link.
7. In the group's settings tab, do not click "Enable" for Macs with Apple silicon or for Apple Vision Pro. Longroad needs the iPhone and the watch.
8. Open the link on a phone that has never had Longroad, and go through "Before you film: is this the exact public build?" in the [shot list](launch-shot-list.md).
9. Give the link to the owner. Keep it out of the repository, which is public: whoever reads it there could join.

For each later build: upload with `--external`, add it to the group, write a new "What to Test", submit.

## Limits, and how long a build lives

| What | Limit | Source |
|---|---|---|
| People outside the team, for one app | 10,000 | Apple |
| People through the public link | 1 to 10,000, set by us | Apple |
| People inside the team | 100 | Apple |
| Life of a build | up to 90 days; then it "becomes unavailable for testers" | Apple. From which day it counts: not verified |
| Builds in review at a time | one for each version | Apple |
| Builds submitted for review | 6 in 24 hours | Apple |
| Review of later builds of the same version | "might not" need a full review | Apple |
| How long a review takes | | Not verified. The pilot plan of 3 November says "usually about a day" |
| Asking for an Apple Watch as a criterion | | Not verified. Apple names device, platform and system version. The description says it instead |
| Paying testers, or selling a place | not allowed (guideline 2.2) | Apple |

## To stop

- **No new people:** in the group, "Manage" next to "Public Link", and disable it. Or lower the limit. Apple does not say what happens to people who have joined; we expect that they
  stay (not verified).
- **A bad build:** under "Builds", choose iOS, open the build, "Expire Build". Nobody can install it any more (Apple). What happens on phones that already have it: not verified. So send
  the repaired build first when there is one.
- **The end of the test:** disable the link, expire the builds, and tell people in the last "What to Test". Their data is on their own phones; deleting the app deletes it.

## Dates

| Day (Seattle) | What |
|---|---|
| by Mon 28 December | The owner's yes (given on Friday 25 December). Contact details and feedback address, and the texts go in |
| Sun 3 January | First build to Beta App Review |
| Fri 8 January | Freeze. The frozen build is a new one, so it goes to review again, the same day: a refusal then still leaves time |
| Tue 12 to Thu 14 January | The videos are filmed on exactly the build the group has |
| about 15 January | The first video. From here no build that changes words or pictures of the videos |
| by 1 April | The next build, at the latest: 90 days after 3 January is 3 April, after 8 January 8 April |

## What App Review may object to

1. **The moving widget.** It plays drawn frames by using timer text in a way Apple did not plan. The API is public, but guideline 2.5.1 asks for APIs to be used "for their intended purposes"
   and 2.4.2 for little power use, and an Apple engineer is reported to have called the method an unsupported hack that can drain the battery
   ([research](../research/2026-11-02-widget-animation-limits.md)). The notes describe it openly, as guideline 2.3.1 asks. **If it is refused,** the first video loses the shots
   with the widget (Video 2 then goes first), the widget's lines come out of the texts above, and testers get no moving widget. A build
   without it takes four small steps and no new code: `LONGROAD_STILL_WIDGET` ([widget-animation.md](../handoffs/widget-animation.md), "A build whose widget does not move"). It
   shows him standing still in the same picture, and a tap opens the app.
2. **Health claims** (guideline 1.4.1: "Apps must clearly disclose data and methodology"). Body age is one whole number on its page; the formula, the sources and how far off it may be are in
   Methods. Check that Methods says so in this build before it goes in.
3. **Hidden features** (2.5.19). The Beta has no test-only screens after D-UI-25: the other rows marked "(beta)" are only in the Internal build. Check it in Settings. The code for the
   Internal build's second night source is in the Beta's binary too; nothing shows it and none of it runs. The store document has a paragraph that says so, the owner's to take or leave
   ([app-store-submission.md](app-store-submission.md), section 5, "Optional paragraph"). It fits into these notes as well.
4. **Privacy** (5.1.1, 5.1.3). The policy must fit the build: next section.

## The privacy policy and this build

The policy (in the app, hosted, and in [privacy-policy.md](../privacy-policy.md)) was written for the App Store build. Three places do not fit a test build:

| It says | In the test build |
|---|---|
| "Longroad is a one-time purchase. The 14-day free trial and the unlock are handled entirely by Apple through the App Store." | There is nothing to buy |
| "If the trial ends or a purchase is refunded, Longroad stops syncing new data …" | There is no trial |
| "If you've turned on sharing with app developers in your iPhone's Analytics & Improvements settings, Apple may share crash reports with us …" | In TestFlight, crash logs are shared automatically (Apple), and the device, its iOS version, the day of the installation, sessions and feedback are shown too |

So the policy has one more section since 25 December 2026, in both languages, and one policy serves both builds:

> **Test Versions.** A test version from Apple's TestFlight has nothing to buy. TestFlight shares with us your iPhone model and iOS version, when you installed the app and how often you open it, crash reports and the feedback you send.

> **测试版。** 从 Apple 的 TestFlight 装的测试版没有任何要买的东西。TestFlight 会把你的 iPhone 型号和 iOS 版本、安装日期、打开次数、崩溃报告和你发的反馈分享给我们。

It is in the app's own text and in `docs/privacy-policy.md` (`PrivacyPolicyContentTests` compares the two), and in the hosted page's source, `docs/privacy-site/index.html`; all three are dated
December 25, 2026. The hosted page is that file since the same day (17:04, on the owner's word), without the link to the support page, which is not hosted yet: it needs an address people may write to,
and goes up with the build that shows its words ([app-store-submission.md](app-store-submission.md), section 9.7). A test link does not need it.

## Sources

Apple, read on 25 December 2026 (UTC): "TestFlight overview", "Provide test information", "Invite external testers", "Add testers to builds", "Stop testing a build", "View build status and
metrics", "TestFlight tester information", "Beta tester feedback", "Provide export compliance information for beta builds" (App Store Connect Help); "Beta App Review Detail", "Beta App
Localization" and "Beta Group" (App Store Connect API); the App Review Guidelines, 1.4.1, 2.2, 2.3.1, 2.4.2, 2.5.1, 2.5.19, 5.1.1 and 5.1.3. Not reachable from this session, so not read:
`testflight.apple.com` and the pages on `www.apple.com`, TestFlight's terms among them.
