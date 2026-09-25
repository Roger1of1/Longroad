# WHOOP 开发者支持询问信（Roger 发送）

> **2026-09-25 注**：本信已按改名前的产品名发出，下文原样保留。产品改名 **Longroad**（阶段 6 计划裁定 R-P6-33），
> OAuth 回调改为 `longroad://whoop/callback`，要在 Developer Dashboard 登记；Dashboard 里的 app 名（WHOOP 授权页上用户看到的名字）
> 也改为 Longroad。后续往来与审批材料用新名，并说明是同一个 app 改名。

发送方式：登录 WHOOP 开发者后台 → [Support](https://developer-dashboard.whoop.com/support) → 提交问题，关联 app 选 **DualVitals**。
目的：提交 App 审批前确认会改变架构的几件事（本地数据保留、无密钥登录、「竞争」条款下的定位），同时铺垫审批与提高限额。
写法（2026-09-24 第二版，Roger 要求「说法灵活、讲清重点、有说服力」）：以会员身份开头，先讲对 WHOOP 的好处（离不开 WHOOP 的夜间数据、互补不替代、隐私、省接口），再问四个问题，最后给出可提供的材料。所有陈述都与已实现的行为一致。

---

**Subject:** DualVitals: pre-approval questions (an on-device companion for WHOOP + Apple Watch)

Hi WHOOP Developer team,

I wear WHOOP around the clock and an Apple Watch during the day. I built DualVitals for people like me. It keeps WHOOP as the source of truth for overnight recovery, adds daytime Apple Watch activity, and turns both into one calm, glanceable home-screen widget. The app is registered in the Developer Dashboard as "DualVitals" (development tier).

Why I think it is good for your members, and for WHOOP:

- **It gives dual-device members a reason to keep WHOOP on every night.** The app depends on WHOOP's overnight data; Apple Watch alone is not enough for it to work.
- **It complements the WHOOP app instead of replacing it.** It does not recreate or display Recovery, Strain or Sleep scores, and it makes no medical claims. It will be a one-time purchase that charges only for its own features.
- **Privacy by design.** No server, no account, no analytics. Data stays on the member's iPhone, is never shared, and is never used to train any model. Disconnecting revokes access (DELETE /v2/user/access) and deletes the credentials on the phone.
- **Light on your API.** About 12 requests per member per day plus a one-time backfill of about 20, with Retry-After and exponential backoff honored.

Before I submit for approval, I'd appreciate your guidance on four points, so I build exactly to your terms, including the version effective October 6, 2026:

1. **On-device history.** My baselines need roughly 60–90 days of a member's own data, stored only on their phone, excluded from iCloud backup, and deleted on disconnect. Is that acceptable under the caching clause? If not, what retention would you allow, and may I keep derived statistics (such as rolling baselines) instead of raw records?
2. **Sign-in for a native app.** Do you support Authorization Code with PKCE (a public client with no secret)? If not, is a minimal token-exchange relay that never sees health data acceptable?
3. **Positioning.** Is the complementary approach above comfortably within the "compete" provisions? Is there anything you would like me to avoid saying or showing?
4. **Approval and scale.** What should the approval submission include, what is a typical timeline, and how do I request a higher daily limit ahead of launch?

I'm happy to share a TestFlight build, screenshots or a short demo video. Thank you for keeping the platform open; it is what made this possible.

Best,
Ruize (Roger) Tang
DualVitals
roger1of1@outlook.com
