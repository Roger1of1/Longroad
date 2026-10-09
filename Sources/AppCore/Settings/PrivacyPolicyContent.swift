import Foundation
import VitalsCore

/// 隐私政策正文（阶段 6 Task 7；第 3.4 节 About 的 Privacy Policy 一行）：设置 › About › Privacy Policy 进 app 内页面显示它。
///
/// 还没有公开托管的网址（要 owner 托管，`AppCoreConstants.Links.privacyPolicy` 缺省 nil）：同一份正文导出在 `docs/privacy-policy.md`
///（英文 + 中文）给 owner 托管用——**改一处要改两处**，`PrivacyPolicyContentTests` 核对两边逐字一致。
///
/// 内容：阶段 5 购买与数据权利计划第 4 节的四段提议句（购买与试用、断开 WHOOP、删除数据、访问结束；访问结束一句按附录 C 写成来源中立）
/// 加上已有的承诺——没有服务器、数据只在这台 iPhone 上计算与保存、只有本人主动操作才导出、健康数据不离开手机且不用于广告、删除 app 即删除
/// 全部数据与钥匙串例外的处理（R-P5-B13）；写清只戴 Apple Watch 时读哪些健康数据、不需要 WHOOP（车道 I，裁定 R-P7-I1）。读项与
/// `HealthReadItem` 的三种受众一致（`everyone`、`appleWatchNights`、`femaleProfile`），措辞与授权说明（`NSHealthShareUsageDescription`）对齐。
///
/// 文案规则同方法页（裁定 R-P5-A7）：英文平实、FDA 一般健康口径（不是医疗器械、不判断有没有健康问题），中文对应；正文过三张禁用表，
///「医疗 / medical」只在页尾的免责句里（与方法页同一句，`MethodsContent.disclaimer`）。产品名一律 Longroad。
public enum PrivacyPolicyContent {

    /// 最后更新日期（页首）。改正文时一并改这里与 `docs/privacy-policy.md`。
    public static let lastUpdated = LocalizedCopy(en: "Last updated October 8, 2026", zhHans: "最后更新：2026 年 10 月 8 日")

    /// 页尾的免责（与方法页、首启同一句）。
    public static let disclaimer: LocalizedCopy = MethodsContent.disclaimer

    public static let sections: [PrivacyPolicySection] = [
        PrivacyPolicySection(topic: .overview, title: LocalizedCopy(en: "The Short Version", zhHans: "简要说明"), paragraphs: [
            LocalizedCopy(
                en: "Longroad has no servers and no accounts. Everything it calculates is calculated on this iPhone, and everything it stores stays on this iPhone.",
                zhHans: "Longroad 没有服务器，也没有账户。所有计算都在这台 iPhone 上完成，存下的数据也只留在这台 iPhone 上。"
            ),
            LocalizedCopy(
                en: "The app sends nothing to us, the developer: not your health data, not how you use the app, nothing at all. There are no ads, no analytics services and no tracking, and your data is never sold or shared.",
                zhHans: "App 不向我们（开发者）发送任何东西：没有健康数据，没有使用情况，什么都没有。没有广告、没有统计分析服务、没有跟踪，你的数据从不出售，也不分享给任何人。"
            ),
            LocalizedCopy(
                en: "Your data leaves this iPhone only when you take it out yourself, as an encrypted backup you export or a diagnostics report you choose to share.",
                zhHans: "只有你亲自操作，数据才会离开这台 iPhone：你导出的加密备份，或你选择分享的运行报告。"
            ),
        ]),
        PrivacyPolicySection(topic: .healthData, title: LocalizedCopy(en: "Health Data Longroad Reads", zhHans: "读取哪些健康数据"), paragraphs: [
            LocalizedCopy(
                en: "With your permission, Longroad reads these from Apple Health: your date of birth, biological sex and wheelchair use; sleep; heart rate, resting heart rate, walking heart rate and heart rate recovery; steps, wheelchair pushes, stand time and walking speed; VO2 max estimates; workouts, with details such as effort level and weather; and the periods you log in Cycle Tracking.",
                zhHans: "经你允许，Longroad 从 Apple 健康读取：生日、生理性别与轮椅使用；睡眠；心率、静息心率、步行心率与心率恢复；步数、轮椅推动次数、站立时间与步行速度；VO2 max 估计值；锻炼记录及其详情（如运动强度、天气）；以及你在「周期跟踪」里记的经期。"
            ),
            LocalizedCopy(
                en: "If Apple Watch is your source for nightly data, it also reads heart rate variability, respiratory rate, blood oxygen, wrist temperature, active energy and physical effort. If your profile in Health is female, it also reads the contraception, pregnancy and lactation you log in Cycle Tracking, only to understand your cycle. It also reads blood pressure readings from a cuff and Apple Watch blood pressure notifications, used only for your body age.",
                zhHans: "如果夜间数据来自 Apple Watch，还读取心率变异性、呼吸率、血氧、腕温、活动能量与体能消耗。如果健康 app 里的档案是女性，还读取你在「周期跟踪」里记的避孕、妊娠与哺乳，只用来理解你的周期。另外读取血压计测的血压与 Apple Watch 的血压提示，只用于身体年龄。"
            ),
            LocalizedCopy(
                en: "Longroad only reads from Apple Health and never writes to it. Health data is used only to draw your scene, energy forecast and trends on this iPhone, and never for advertising or marketing. You can turn off any of these permissions at any time in the Health app under Sharing, then Apps.",
                zhHans: "Longroad 只读取 Apple 健康，从不写入。健康数据只用来在这台 iPhone 上画出你的画面、精神预报与趋势，从不用于广告或营销。随时可以在健康 app「共享」里的 App 中关掉任何一项权限。"
            ),
        ]),
        PrivacyPolicySection(
            topic: .appleWatchOnly, title: LocalizedCopy(en: "If You Only Wear Apple Watch", zhHans: "只戴 Apple Watch 时"), paragraphs: [
                LocalizedCopy(
                    en: "You don't need WHOOP to use Longroad. If Apple Watch is your source for nightly data and WHOOP isn't connected, Longroad gets everything it needs from Apple Health on this iPhone and never contacts WHOOP.",
                    zhHans: "用 Longroad 不需要 WHOOP。夜间数据来自 Apple Watch、又没有连接 WHOOP 时，Longroad 需要的一切都从这台 iPhone 上的 Apple 健康读取，从不联系 WHOOP。"
                ),
                LocalizedCopy(
                    en: "In that case, the data it reads is the Apple Health list above, including the overnight readings Apple Watch records while you wear it to sleep.",
                    zhHans: "这时它读取的就是上面列出的 Apple 健康数据，包括你戴 Apple Watch 睡觉时手表记下的夜间读数。"
                ),
            ]
        ),
        PrivacyPolicySection(topic: .whoop, title: LocalizedCopy(en: "If You Connect WHOOP", zhHans: "连接 WHOOP 时"), paragraphs: [
            LocalizedCopy(
                en: "WHOOP is optional. If you connect it, Longroad uses WHOOP's official API to download your recovery, sleep, cycle and workout records directly from WHOOP to this iPhone. Nothing passes through a server of ours.",
                zhHans: "WHOOP 是可选的。连接之后，Longroad 经 WHOOP 官方 API 把你的恢复、睡眠、周期与锻炼记录直接从 WHOOP 下载到这台 iPhone，中间不经过我们的任何服务器。"
            ),
            LocalizedCopy(
                en: "Your WHOOP sign-in and any credentials you enter are kept in this iPhone's keychain and never leave it. How WHOOP handles the data in your WHOOP account is covered by WHOOP's own privacy policy.",
                zhHans: "WHOOP 的登录信息与你填入的凭据存在这台 iPhone 的钥匙串里，不会离开它。WHOOP 账户里的数据如何处理，以 WHOOP 自己的隐私政策为准。"
            ),
        ]),
        PrivacyPolicySection(topic: .disconnectingWhoop, title: LocalizedCopy(en: "Disconnecting WHOOP", zhHans: "断开 WHOOP"), paragraphs: [
            LocalizedCopy(
                en: "When you disconnect WHOOP in Settings, the app asks WHOOP to revoke its access to your WHOOP account and deletes the WHOOP credentials from your iPhone. You can keep the WHOOP history already on your iPhone, or choose to delete it together with everything the app calculated from it. Your focus sessions, personal experiment records and what you entered under How I Feel (check-ins and unwell marks) stay.",
                zhHans: "在设置里断开 WHOOP 时，app 会请 WHOOP 撤销它对你 WHOOP 账户的访问，并删除 iPhone 上的 WHOOP 凭据。已经在 iPhone 上的 WHOOP 历史可以保留，也可以连同 app 由它算出的一切一起删除。你的专注会话、个人实验记录与你在「我的感觉」里记下的（打卡与身体不适）都会保留。"
            ),
        ]),
        PrivacyPolicySection(topic: .storage, title: LocalizedCopy(en: "Where Your Data Is Kept", zhHans: "数据存在哪里"), paragraphs: [
            LocalizedCopy(
                en: "Longroad keeps its data in its own storage on this iPhone, which only the app and its widgets can read. That storage is excluded from iCloud Backup, so it isn't copied to iCloud.",
                zhHans: "Longroad 的数据存在这台 iPhone 上它自己的存储里，只有 app 和它的小组件能读。这份存储排除在 iCloud 备份之外，不会被复制到 iCloud。"
            ),
            LocalizedCopy(
                en: "Notifications are created on this iPhone. Longroad doesn't use a push notification service.",
                zhHans: "通知在这台 iPhone 上生成，Longroad 不使用推送服务。"
            ),
        ]),
        PrivacyPolicySection(
            topic: .backupsAndDiagnostics, title: LocalizedCopy(en: "Backups and Diagnostics", zhHans: "备份与运行报告"), paragraphs: [
                LocalizedCopy(
                    en: "The only way to copy your data off this iPhone is the encrypted export in Settings. A backup is made only when you ask for one, is encrypted with a passphrase you choose, and goes only where you send it. Longroad never exports anything on its own.",
                    zhHans: "把数据带出这台 iPhone 的唯一途径，是设置里的加密导出。备份只在你要求时生成，用你设的口令加密，只去你发送的地方。Longroad 从不自行导出任何东西。"
                ),
                LocalizedCopy(
                    en: "If you choose to share diagnostics from Settings, Longroad first shows you the full report. It covers how the app is running (versions, counts, error codes, and how much processor time and memory it used) and contains no health values, WHOOP IDs or tokens. It's shared only if you send it.",
                    zhHans: "在设置里选择分享运行报告时，Longroad 会先给你看报告全文。报告只讲 app 的运行情况（版本、计数、错误码，以及用了多少处理器时间与内存），不含任何健康数值，也不含 WHOOP 的编号或令牌；只有你自己发送才会分享出去。"
                ),
                LocalizedCopy(
                    en: "If you've turned on sharing with app developers in your iPhone's Analytics & Improvements settings, Apple may share crash reports with us under Apple's terms.",
                    zhHans: "如果你在 iPhone 的「分析与改进」设置里打开了与 App 开发者共享，Apple 可能按它的条款把崩溃报告提供给我们。"
                ),
            ]
        ),
        PrivacyPolicySection(topic: .purchases, title: LocalizedCopy(en: "Purchases and Free Trial", zhHans: "购买与免费试用"), paragraphs: [
            LocalizedCopy(
                en: "Longroad is a one-time purchase. The 14-day free trial and the unlock are handled entirely by Apple through the App Store. We never see your payment details or Apple ID; the app only receives Apple's signed record of which of the two products you obtained and when, and it checks that record on your iPhone.",
                zhHans: "Longroad 是一次性购买。14 天免费试用与解锁完全由 Apple 经 App Store 处理。我们看不到你的付款信息或 Apple ID；app 只收到 Apple 签名的记录，写着你得到了两件商品中的哪一件、在什么时候，并在你的 iPhone 上核对这份记录。"
            ),
        ]),
        PrivacyPolicySection(topic: .accessEnds, title: LocalizedCopy(en: "When Access Ends", zhHans: "访问结束时"), paragraphs: [
            LocalizedCopy(
                en: "If the trial ends or a purchase is refunded, Longroad stops syncing new data and stops its daily analysis until you unlock it. The data already on your iPhone stays there until you delete it, and you can still export or delete it at any time.",
                zhHans: "试用到期或购买被退款后，Longroad 停止同步新数据、停止每天的分析，直到你解锁。已经在 iPhone 上的数据留在那里，直到你删除；导出与删除随时都可以做。"
            ),
        ]),
        PrivacyPolicySection(topic: .deletingData, title: LocalizedCopy(en: "Deleting Your Data", zhHans: "删除你的数据"), paragraphs: [
            LocalizedCopy(
                en: "Delete All Data in Settings removes everything Longroad stored on your iPhone, including WHOOP credentials. It doesn't change data in Apple Health or in your WHOOP account, and it doesn't undo your App Store purchase (you can restore it).",
                zhHans: "设置里的「删除全部数据」会删除 Longroad 存在你 iPhone 上的一切，包括 WHOOP 凭据。它不改动 Apple 健康或你 WHOOP 账户里的数据，也不撤销你在 App Store 的购买（可以恢复购买）。"
            ),
            LocalizedCopy(
                en: "Deleting the app also deletes its data. If any WHOOP credentials remain in the iOS keychain after the app is deleted, the app removes them the next time it's installed.",
                zhHans: "删除 app 也会删除它的数据。如果删除 app 之后 iOS 钥匙串里还留着 WHOOP 凭据，下次安装时 app 会把它们删掉。"
            ),
        ]),
        PrivacyPolicySection(topic: .generalWellness, title: LocalizedCopy(en: "Health Information", zhHans: "健康信息"), paragraphs: [
            LocalizedCopy(
                en: "Longroad is a general wellness app. Its scene and suggestions help you notice patterns in your own sleep, activity and energy. They don't tell you whether you have any health condition.",
                zhHans: "Longroad 是一般健康类 app。它的画面与建议帮你留意自己睡眠、活动与精神头的规律，不判断你是否有任何健康问题。"
            ),
        ]),
        PrivacyPolicySection(topic: .changes, title: LocalizedCopy(en: "Changes to This Policy", zhHans: "政策变更"), paragraphs: [
            LocalizedCopy(
                en: "If this policy changes, the updated version will appear in the app with a new date. If you have questions, contact us through the support link on Longroad's App Store page.",
                zhHans: "这份政策如有变更，更新后的版本会带着新的日期出现在 app 里。有疑问的话，请通过 Longroad 在 App Store 页面上的支持链接联系我们。"
            ),
        ]),
    ]
}
