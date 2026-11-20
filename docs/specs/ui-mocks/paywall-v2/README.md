# Paying for Longroad: a clickable demo (20 November 2026)

What a person sees when they pay for Longroad: inside the app, and from an ad. It shows only the user's side: Apple's in-app
purchase (StoreKit 2), the web checkout that RevenueCat Web Billing on Stripe would run later, and PostHog's opt-in consent.
**A demo:** no app code changed, no SDK, no real payment. Every screen carries a "演示 · 不会扣款 / Demo · no charge" tag.
Anything in the burnt-orange dashed style is a note of the demo, not part of the design.

## The prices (decided)

Roger's pricing baseline of 20 November 2026 (CLAUDE.md, "Pricing baseline"; change it only with his say):

| Plan | Price | Trial | Role |
|---|---|---|---|
| 年付 / Yearly, selected by default | $39.99 a year (about $3.33 a month) | 14 days free, then renews automatically | The main plan |
| 月付 / Monthly | $7.99 a month | none | The anchor: the yearly costs about five months of it |
| 永久 / Lifetime | $99.99; $59.99 early-bird for the first three months after launch | none | For people who do not want a subscription |

**Apple only at launch.** Launch sells through StoreKit 2 alone, so route A's paywall has one main button and no "在网页上订阅"
button. The in-app web button (and the in-app screens that went with it: the note before Safari, the web checkout, "一切就绪")
is deferred until paid ads start; those screens are in this folder's history at `de3c6d69`. Route B, the web checkout from
an ad, is kept as the design for that later step; the web sells the yearly plan only for now.

## Open it

- `index.html` is one self-contained file (fonts, pictures and marks inlined, about 640 KB): open it in a browser, on a
  computer or a phone. It opens in Chinese; the switch at the top changes to English (`?lang=en` too).
- **流程总览 / Flow overview** shows both routes in order with step numbers; tap any screen to click through from there.
  **逐屏点击 / Click through** is one phone you tap like the app, with the step list beside it; `?s=a2` opens a screen directly.
  On the paywall, tapping a plan selects it: the button and the note under it follow, and so do Apple's sheet, "欢迎加入" and
  Settings after it.
- `screenshots/zh/` and `screenshots/en/`: one PNG per screen (402 x 874 pt at 2x, iPhone 17 Pro). `screenshots/flow-a-zh.jpg`,
  `flow-b-zh.jpg` and the `-en` pair are the contact sheets, each route's screens in order with their step numbers.

## The screens

Route A, inside the app (Apple only):

| Step | File | Screen |
|---|---|---|
| A1 | `01-home-trial` | Home with a card "试用还剩 3 天": tap "看看方案" |
| A2 | `02-paywall` | The paywall: three plans, yearly selected. Each plan's billed price is its biggest number (Apple guideline 3.1.2): "$39.99/年" with "14 天免费，之后每年 $39.99，自动续订；试用结束前至少 24 小时取消即不扣费" and, smaller, "约 $3.33/月"; "$7.99/月" with "年付只相当于 5 个月"; "$59.99 一次买断" with "早鸟价，上线后 3 个月内" and $99.99 struck through. One main button, "开始 14 天免费试用" |
| A2 | `03-paywall-included` | Scrolled: the button, restore purchases, terms, privacy, and what's included (the catalog's six items, "每种方案都有") |
| A2 | `04-paywall-monthly` | Monthly picked: the button reads "订阅 · $7.99/月" |
| A2 | `05-paywall-lifetime` | Lifetime picked: the button reads "买断 · $59.99" |
| A3 | `06-apple-sheet` | A neutral stand-in where Apple's own purchase sheet appears (Face ID), naming the plan picked. Apple's interface and logo are not drawn |
| A4 | `07-welcome` | Back in the app: "欢迎加入" on Home |
| A5 | `08-settings-yearly` | Settings › Longroad 订阅, yearly: plan, trial until Dec 4, next charge Dec 4 · $39.99, renews each year; manage in Apple's subscription settings; restore purchases |
| A5 | `09-settings-monthly` | The same, monthly: next charge Dec 20 · $7.99, renews each month |
| A5 | `10-settings-lifetime` | The same, lifetime: "永久 · 已买断", paid Nov 20 · $59.99 at the early-bird price, nothing renews; restore purchases on a new iPhone |
| A6 | `11-analytics-consent` | "帮助改进 Longroad": off by default; what would be sent (screens opened, buttons tapped, a random ID) and what never is (health numbers, state words, Health data, the screen); changeable in Settings › 隐私 |

Route B, from an ad (web first, for paid acquisition; deferred until ads start):

| Step | File | Screen |
|---|---|---|
| B1 | `12-landing` | longroadhealth.com: the picture, the App Store subtitle "Your day, drawn as a hillside", 14 days free, then $39.99/年 |
| B2 | `13-checkout-from-ad` | Checkout: the yearly plan only, $0 today, $39.99 a year from Dec 4; email, card or Apple Pay (plain text), the trial terms, "Payments processed by Stripe" as plain text |
| B3 | `14-get-the-app` | Paid, two more steps: get the app, then "在 Longroad 中打开" |
| B4 | `15-linked` | The app opens from that one-tap link (RevenueCat redemption link): linked and unlocked, no account |
| B5 | `16-settings-web` | Settings › Longroad 订阅, bought on the web: managed on longroadhealth.com |

## Notes for whoever builds it

- **Price prominence.** Apple's guideline 3.1.2 wants the amount billed to be the clearest price: here it is the large number on
  each plan, with the per-month equivalent and the struck-through regular price smaller. The auto-renewal terms sit on the
  yearly plan itself and under the button.
- **One button.** The main button follows the plan picked: "开始 14 天免费试用", "订阅 · $7.99/月", "买断 · $59.99". It is
  pen-outlined (D-UI-15's primary style). The radio for each plan sits in the card's margin column, where the marks go.
- **Lifetime is not a subscription:** a non-consumable purchase in StoreKit 2. Settings shows "永久 · 已买断" with no "管理订阅"
  link; "恢复购买" brings it back on a new iPhone. The early-bird label and the struck-through $99.99 have to come off when the
  three months end.
- **The trial.** As drawn, the yearly plan carries its own 14-day free trial from the day of subscribing (an Apple introductory
  offer, a Stripe trial on the web), and A1 still shows the app's current no-payment trial, so someone in it would get 14 more
  days. That is a product choice, open below.
- **The web, later.** If the in-app web button comes back (US storefront only, under the court-ordered link-out rules), Apple
  may require parity: the two buttons the same size and style, saying the same price. Check the rules again before building.
- **Wording to check with a lawyer:** the auto-renewal terms (the paywall, the checkout), the 24-hour cancellation line (Apple's
  rule for its subscriptions; the web can allow up to the end), the early-bird wording, and the consent sheet (Washington's My
  Health My Data Act; CLAUDE.md's PostHog conditions). Adding RevenueCat or PostHog also changes the privacy policy, the App
  Store privacy label and the privacy manifests (CLAUDE.md).
- **The look** follows the app: product v3's Home (the stand-in washes and the illustrator's figure, `product-v3/a`), the pad
  and its cards (tokens from `tools/notebook-icons/tokens.json`), the app's own marks (`Shared/Notebook.xcassets/Notebook`),
  its fonts and the app icon. The web pages are Longroad's own; they imitate neither Stripe's nor Apple's checkout.
- **Copy** reuses the catalog's `paywall.*` items ("What's included", "恢复购买", the data line) and its voice.

## Open questions for Roger

1. The trial: keep today's no-payment 14-day trial in the app and add the yearly plan's own 14 days (as drawn), or let the
   yearly plan's trial be the only one (then onboarding's trial page leads to the paywall)?
2. When to ask for analytics consent: here it is asked once after "欢迎加入" and lives in Settings › 隐私.
3. For the web route, later: whether the checkout offers Apple Pay, and whether it needs an email at all (RevenueCat's
   redemption link works without an account; the email carries the receipt and the manage link).
4. The domain longroadhealth.com is assumed.

## How it is made

`src/template.html` holds every word and the layout; `build.py` inlines the assets into `index.html`
(`python3 build.py`; fontTools with brotli subsets the fonts when installed, Pillow is needed). `shoot.js` renders the
screenshots with Playwright's Chromium (`node shoot.js`, or `node shoot.js a2 b1` for some screens) and quantizes them with
pngquant when it is installed. The Chinese in the screenshots is Noto Sans CJK SC (Linux); on a Mac the page uses PingFang SC,
with the same line breaks (Chinese breaks between phrases, never inside a word).
