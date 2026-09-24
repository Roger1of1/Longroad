# WHOOP 开发者支持询问信（草稿，Roger 发送）

发送方式：登录 WHOOP 开发者后台 → [Support](https://developer-dashboard.whoop.com/support) → 提交问题，关联 app 选 **DualVitals**。
目的：在提交 App 审批前，确认三件会改变架构的事（本地数据保留、无密钥登录、「竞争」条款下的定位）。

---

**Subject:** Pre-approval questions for DualVitals (on-device iOS app, no server)

Hello WHOOP Developer team,

I'm building **DualVitals**, an iOS app for WHOOP members who also wear an Apple Watch. It is registered in the Developer Dashboard as "DualVitals" (currently in the 10-member development tier). Before I submit for app approval, I'd like to confirm a few points so the app is built to your terms, including the version effective October 6, 2026.

**What the app does**
- It combines a member's WHOOP overnight data (recovery, HRV, sleep, cycles, workouts) with daytime Apple Watch data (steps, activity) to answer one question each morning: how hard to push today, shown as a simple home-screen widget.
- It is complementary, not a replacement: it does not re-create or display WHOOP's Recovery, Strain or Sleep scores. WHOOP stays the member's source of truth for overnight recovery; our goal is to make WHOOP data more useful for people who also carry an Apple Watch during the day.
- Everything runs on the member's iPhone. There is no DualVitals server, no account, no analytics, and no data is shared with anyone. WHOOP data is never used to train any model. Privacy policy: [URL to be made public before submission].
- It will be a paid app (a one-time purchase on the US App Store), charging only for our own functionality.

**Questions**
1. **On-device retention.** Our statistical baselines need about 60–90 days of history (for example, a 60-day median of sleep timing and multi-week HRV baselines). The data is stored only on the member's own device, is excluded from iCloud backup, and is deleted when the member disconnects WHOOP. Is on-device retention of this history permitted under the caching clause? If not, what retention period applies, and may we keep derived statistics (such as rolling baselines) that are not copies of WHOOP records?
2. **OAuth for a native app without a server.** Does WHOOP support a public-client flow (Authorization Code with PKCE, no client secret) for native mobile apps? If not, is a minimal token-exchange endpoint that only handles the code exchange and refresh, and never sees member health data, acceptable?
3. **Positioning.** Given the "compete" and "substantially the same" provisions, is the complementary positioning described above acceptable? Is there anything you would want us to avoid showing or saying?
4. **Approval.** What materials and designs do you need for app approval, and is there a typical review timeline?
5. **Rate limits.** Each member uses about 12 requests per day, plus a one-time backfill of about 20 requests at setup. The default 10,000 requests/day would support roughly 800 members; how do we request an increase when we get close?

Thank you for your time. I'm happy to share builds or screenshots.

Best regards,
Roger Tang
DualVitals
roger1of1@outlook.com
