# Paying for a yearly Longroad: a clickable demo (20 November 2026)

What a person sees when they pay for Longroad once it moves to a yearly subscription: inside the app, and from an ad. It
shows only the user's side of the flow that RevenueCat would later run (Apple in-app purchase, and RevenueCat Web Billing on
Stripe for the web checkout with the US storefront's link-out) and PostHog's opt-in consent. **A demo:** no app code changed,
no SDK, no real payment. Every screen carries a "演示 · 不会扣款 / Demo · no charge" tag, and every price is a placeholder,
marked "价格待定 / price TBD" ($29.99 a year is not a decision). Anything in the burnt-orange dashed style is a note of the
demo, not part of the design.

## Open it

- `index.html` is one self-contained file (fonts, pictures and marks inlined, about 630 KB): open it in a browser, on a
  computer or a phone. It opens in Chinese; the switch at the top changes to English (`?lang=en` too).
- **流程总览 / Flow overview** shows both routes in order with step numbers; tap any screen to click through from there.
  **逐屏点击 / Click through** is one phone you tap like the app, with the step list beside it; `?s=a2` opens a screen directly.
- `screenshots/zh/` and `screenshots/en/`: one PNG per screen (402 x 874 pt at 2x, iPhone 17 Pro). `screenshots/flow-a-zh.jpg`,
  `flow-b-zh.jpg` and the `-en` pair are the contact sheets, each route's screens in order with their step numbers.

## The screens

Route A, inside the app (US App Store):

| Step | File | Screen |
|---|---|---|
| A1 | `01-home-trial` | Home with a card "试用还剩 3 天": tap "看看方案" |
| A2 | `02-paywall` | The paywall: one plan, Longroad 年度; 14 days free from the day you subscribe; then $29.99 a year; cancel at least 24 hours before the trial ends; two buttons of equal size, style and prominence, "通过 Apple 订阅 · $29.99/年" and "在网页上订阅 · $29.99/年" |
| A2 | `03-paywall-included` | Scrolled: what's included (the catalog's six items), restore purchases, terms, privacy |
| A3 Apple | `04-apple-sheet` | A neutral stand-in where Apple's own purchase sheet appears (Face ID). Apple's interface and logo are not drawn |
| A3 web | `05-web-note` | The app's own note: "将在 Safari 打开 longroadhealth.com 完成付款" |
| A4 web | `06-web-checkout` | Checkout on longroadhealth.com: email, card or Apple Pay (plain text), $0 today, the trial terms, "Payments processed by Stripe" as plain text |
| A5 web | `07-web-done` | "一切就绪" and "回到 Longroad" (the button opens the app and links the purchase) |
| A6 | `08-welcome` | Back in the app: "欢迎加入" on Home. Both routes end here |
| A7 web | `09-settings-web` | Settings › Longroad 订阅: plan, trial end, next charge, bought on the web; manage on longroadhealth.com; restore purchases |
| A7 Apple | `10-settings-apple` | The same, bought through Apple; manage in Apple's subscription settings |
| A8 | `11-analytics-consent` | "帮助改进 Longroad": off by default; what would be sent (screens opened, buttons tapped, a random ID) and what never is (health numbers, state words, Health data, the screen); changeable in Settings › 隐私 |

Route B, from an ad (web first, for paid acquisition):

| Step | File | Screen |
|---|---|---|
| B1 | `12-landing` | longroadhealth.com: the picture, the App Store subtitle "Your day, drawn as a hillside", 14 days free |
| B2 | `13-checkout-from-ad` | The same checkout as A4 |
| B3 | `14-get-the-app` | Paid, two more steps: get the app, then "在 Longroad 中打开" |
| B4 | `15-linked` | The app opens from that one-tap link (RevenueCat redemption link): linked and unlocked, no account |

## Notes for whoever builds it

- **Parity.** The two paywall buttons are the same component, size and weight, and say the same price, because Apple may
  require parity between its in-app purchase and an external purchase link. Both are pen-outlined (D-UI-15's primary style).
- **US only.** "在网页上订阅" appears only in the US storefront build; elsewhere the paywall has the Apple button alone. The
  link-out rests on the US court-ordered rules; check them again before building.
- **The trial.** As drawn, the subscription carries its own 14-day free trial from the day of subscribing (an Apple
  introductory offer, a Stripe trial), so someone in the app's current no-payment trial would get 14 more days. That is a
  product choice, open below.
- **Wording to check with a lawyer:** the auto-renewal terms (the paywall, the checkout), the 24-hour cancellation line (Apple's
  rule for its subscriptions; the web can allow up to the end), and the consent sheet (Washington's My Health My Data Act;
  CLAUDE.md's PostHog conditions). Adding RevenueCat or PostHog also changes the privacy policy, the App Store privacy label and
  the privacy manifests (CLAUDE.md).
- **The look** follows the app: product v3's Home (the stand-in washes and the illustrator's figure, `product-v3/a`), the pad
  and its cards (tokens from `tools/notebook-icons/tokens.json`), the app's own marks (`Shared/Notebook.xcassets/Notebook`),
  its fonts and the app icon. The web pages are Longroad's own; they imitate neither Stripe's nor Apple's checkout.
- **Copy** reuses the catalog's `paywall.*` items ("What's included", "恢复购买", the data line) and its voice.

## Open questions for Roger

1. The trial: keep today's no-payment 14-day trial in the app and add the subscription's own 14 days (as drawn), or let the
   subscription's trial be the only one (then onboarding's trial page asks for Apple or the web)?
2. Price and the plan's name (placeholders: $29.99 a year, "Longroad 年度").
3. When to ask for analytics consent: here it is asked once after "欢迎加入" and lives in Settings › 隐私.
4. Whether the web checkout offers Apple Pay, and whether the web route needs an email at all (RevenueCat's redemption link
   works without an account; the email carries the receipt and the manage link).
5. The domain longroadhealth.com is assumed.

## How it is made

`src/template.html` holds every word and the layout; `build.py` inlines the assets into `index.html`
(`python3 build.py`; fontTools subsets the fonts when installed, Pillow is needed). `shoot.js` renders the screenshots with
Playwright's Chromium (`node shoot.js`, or `node shoot.js a2 b1` for some screens) and quantizes them with pngquant when it is
installed. The Chinese in the screenshots is Noto Sans CJK SC (Linux); on a Mac the page uses PingFang SC, with the same line
breaks (Chinese breaks between phrases, never inside a word).
