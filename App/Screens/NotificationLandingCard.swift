import AppCore
import AppPresentation
import SwiftUI

/// 通知落点卡片（Field Notebook 第 3 步；样稿 focus-and-feeling p7 周报、p8 负荷提醒；阶段 6 裁定 R-P6-12）：点开急性或周报通知进 app 时
/// 放在这一页上的一张索引卡（`IndexCard`：页边的铃、小型大写的「Weekly summary」/「Strain alert」+ 日子、关闭键；since 28 October
/// 2026 one of Home's cards, D-UI-15, with a printed rule under its head instead of the double line and the ruled lines）——
/// 原标题与正文（`NotificationCopy.render` 按此刻的 app 语言重新渲染）+ 两个描边药丸 Useful / Not relevant。不存、不成列表
///（规格 7.4「变化收件箱没有界面」）；锁定时不显示（模型丢弃）。
///
/// - **日子**（D-UI-10 第 15 条）：不加送达时刻，只写能从通知 id 推出的那一天（`LandingStamp`：周报是那个星期日；Apple 夜的负荷提醒写
///   「那一夜」；WHOOP 的周期号推不出，不写）。
/// - **答了之后**：两个药丸换成钢笔勾 +「Thanks. Noted as useful.」，停 1.1 秒（样稿）再交给 `onFeedback`（场景屏模型先收起再记一次反馈）；
///   卡片在这 1.1 秒里消失也照样交出，答过的不丢。关闭键在没答时读「Close without answering」、不记任何东西（`onDismiss`）；
///   答过之后（「Thanks」停留的那 1.1 秒里）读「Close」，按下直接交出那个答案（`onFeedback`），不丢弃——之后被取消的那次交出
///   落在模型的 `heldLanding` 守卫上，不会记两次。
/// - 样稿的量值行（「98 bpm」+ 四个周日的小图）不画：`NotificationLanding` 不带度量，要另读 Insights（未做、待 owner 定，
///   记在 docs/progress.md 第 7 节）。
/// - 初始化器（首页 `NotificationLandingCard(landing:onFeedback:onDismiss:onCheckIn:)`；DEBUG 的 `-DVScreen landing` 把样例落点放进落点端口，
///   走同一条路径，不直接调它）。
/// - **Check-in** (decision 12, F14, 1 November 2026): under an acute card, the existing "How do you feel?" link
///   (`scene.link.checkIn`, Home's footer link and the same check-in), so the alert offers the one-tap feel check-in. Not on a
///   weekly card, and not without `onCheckIn`.
///
/// `onFeedback` 的参数：the landing's notification ID (the card's own, so that an answer is recorded against the notification it
/// was given for, UI review U10) and true = 有用。The caller gives each landing its own card (`.id(landing.notificationID)`), so
/// an answer never carries over to the next notification's card.
struct NotificationLandingCard: View {
    let landing: NotificationLanding
    let onFeedback: (_ notificationID: String, _ useful: Bool) -> Void
    let onDismiss: () -> Void
    /// Opens the check-in (Home's `HomeActions.checkIn`); nil shows no link.
    var onCheckIn: (() -> Void)? = nil

    /// 答了之后停多久再交出（样稿 1.1 秒）。
    static let notedHold: Duration = .milliseconds(1_100)

    /// 本人的回答（true = 有用）；答过之后两个药丸换成「Thanks」一行。
    @State private var answer: Bool?

    /// The card's card (a constant, see `NotebookMetrics` in NotebookPiece.swift).
    private static let cardSeed: Int = 11

    var body: some View {
        IndexCard(
            seed: Self.cardSeed,
            mark: .bell,
            label: kindLabel,
            stamp: stamp,
            close: NotebookCloseAction(identifier: AccessibilityID.Scene.landingDismiss, spokenLabel: closeLabel, action: closeTapped)
        ) {
            cardBody
        }
        .privacySensitive()
        .accessibilityIdentifier(AccessibilityID.Scene.landingCard)
        // Put on the page once per notification: it comes down from above, and can be flicked away until it is answered.
        .arrivesOnce(at: "home.landing", content: MotionFingerprint.of(landing.notificationID), rule: .newContent, style: .landing)
        .flickedAway(isEnabled: answer == nil, onFlick: onDismiss)
        .task(id: answer) { await commit(answer) }
    }

    // MARK: - 卡头

    private var kindLabel: Text {
        switch landing.kind {
        case .weekly: Text("landing.kind.weekly")
        case .acuteInitial, .acuteEscalation: Text("landing.kind.acute")
        }
    }

    private var stamp: Text? {
        guard let landingStamp = LandingStamp.make(
            notificationID: landing.notificationID,
            weeklyPrefix: AppCoreConstants.Notification.weeklyIDPrefix,
            acutePrefix: AppCoreConstants.Notification.acuteIDPrefix
        ), let day = landingStamp.startOfDay(in: .current) else { return nil }
        switch landingStamp {
        case .weekly:
            return Text(day, format: Self.dayFormat)
        case .night:
            return Text("landing.stamp.night \(day, format: Self.dayFormat)")
        }
    }

    /// 「Sun, Oct 5」（按 app 的语言）。
    private static let dayFormat: Date.FormatStyle = .dateTime.weekday(.abbreviated).month(.abbreviated).day()

    // MARK: - 卡身

    /// 标题 20、正文 15（样稿 `.card h2`、`.card p`），然后两个药丸或「Thanks」一行。
    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: landing.title)
                .notebookText(.sectionTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: landing.body)
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            if let answer {
                PenCheckNote(answer ? Text("landing.noted.useful") : Text("landing.noted.notRelevant"))
                    .padding(.top, 10)
            } else {
                actions
                    .padding(.top, 10)
            }
            if let onCheckIn, landing.kind != .weekly {
                checkInLink(onCheckIn)
                    .padding(.top, 10)
            }
        }
    }

    /// "How do you feel?" with the check-in mark, as on Home's footer (decision 12, F14). Moved out by the style's side padding,
    /// so the mark starts on the text column that the title, the body and the two pills share (it sat 10 pt right of it,
    /// `landingAcute_*` of the 9 November 2026 Mac round).
    private func checkInLink(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                Text("scene.link.checkIn")
            } icon: {
                MarkImage(.checkIn)
            }
        }
        .buttonStyle(.notebookSecondary)
        .accessibilityIdentifier(AccessibilityID.Scene.landingCheckIn)
        .padding(.leading, -NotebookSecondaryButtonStyle.sidePadding)
    }

    /// Useful / Not relevant（样稿 `.card-acts .pill`：最小宽 96）；一行放不下就上下排。On the card (D-UI-15), with no ruled lines
    /// to cover, the pills have no fill of their own. Side by side or stacked, one pair of buttons (`RowOrColumnLayout`), not a
    /// `ViewThatFits` with two copies (the audit flags texts in its hidden copy, see `RowOrColumnLayout`).
    private var actions: some View {
        RowOrColumnLayout(rowSpacing: 8, columnSpacing: 8) {
            usefulButton
            notRelevantButton
        }
    }

    private var usefulButton: some View {
        Button {
            answer = true
        } label: {
            Text("landing.useful")
        }
        .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
        .accessibilityIdentifier(AccessibilityID.Scene.landingUseful)
    }

    private var notRelevantButton: some View {
        Button {
            answer = false
        } label: {
            Text("landing.notRelevant")
        }
        .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
        .accessibilityIdentifier(AccessibilityID.Scene.landingNotRelevant)
    }

    // MARK: - 动作

    /// 关闭键的读屏标签：没答时「Close without answering」；答过之后回落到 `common.close`（「Close」）。
    private var closeLabel: Text? {
        answer == nil ? Text("landing.close") : nil
    }

    /// 关闭：没答过就收起、不记；答过了就把答案交出去（答过的不丢）。
    private func closeTapped() {
        if let answer {
            onFeedback(landing.notificationID, answer)
        } else {
            onDismiss()
        }
    }

    /// 答了：停 1.1 秒再交出（被取消——卡片先消失——也照样交出）。
    private func commit(_ useful: Bool?) async {
        guard let useful else { return }
        try? await Task.sleep(for: Self.notedHold)
        onFeedback(landing.notificationID, useful)
    }
}

#if DEBUG
/// 预览：周报（有日子）与 WHOOP 夜的负荷提醒（推不出日子）；浅色与深色。
private struct NotificationLandingCardPreview: View {
    var body: some View {
        VStack(spacing: 24) {
            NotificationLandingCard(
                landing: NotificationLanding(
                    notificationID: AppCoreConstants.Notification.weeklyIDPrefix + "351", kind: .weekly, title: "This week’s change",
                    body: "Your sleeping resting heart rate has trended higher over the past 8 weeks. One thing this week: Add one outdoor cardio session"
                ),
                onFeedback: { _, _ in }, onDismiss: {}
            )
            NotificationLandingCard(
                landing: NotificationLanding(
                    notificationID: AppCoreConstants.Notification.acuteIDPrefix + "4f1c2b9e", kind: .acuteInitial,
                    title: "Your nights point to extra strain",
                    body: "Your sleeping resting heart rate has been above your usual range for 3 nights in a row. Your breathing rate was also above your usual range. Take it easy today and rest well."
                ),
                onFeedback: { _, _ in }, onDismiss: {}, onCheckIn: {}
            )
        }
        .padding(.horizontal, NotebookMetrics.pieceInset)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Landing card, light") {
    NotificationLandingCardPreview()
}

#Preview("Landing card, dark") {
    NotificationLandingCardPreview()
        .preferredColorScheme(.dark)
}
#endif
