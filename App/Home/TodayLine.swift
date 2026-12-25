import AppPresentation
import SwiftUI

/// 首页「今天」一行（样稿 `.today`；D-UI-9、D-UI-10 第 21 条）：页边栏里一个小标（`Today` / `Now`，`TodayLineLabel`），
/// 正文列里那一句（可折行、不截断）。Since D-UI-14 (26 October 2026, mock A2) both are upright Alegreya Sans: the verdict in
/// Medium 30 with lining figures, Home's largest line (`homeVerdict`), the label in Medium 14 (`homeLabel`), no italics and no
/// letter-spaced small caps. 一句是什么由 `SceneChrome.resolve` 定（裁定 R-P6-22 的优先级表不变）：
/// 临时提示、需要本人处理的事（钢笔链接，开设置的那一页）、试用将尽（钢笔链接，开付费墙）、首跑、快照的字幕行。
///
/// - 首跑「Getting your history」下面一条钢笔蓝的细横线随回填填满（A11：一句定性话 + 一条线，不出数字）；读屏读三档词
///   （`ProgressBucket`：Just started / Halfway through / Almost done）。
/// - 锁定、权益未判定、空行：这一行不画（调用方不放）。标识 `scene.chromeLine` 挂在整行上（容器，里面的链接照常可点）；
///   两个链接各带 `scene.setupPrompt` / `scene.trialEndingSoon`。
struct TodayLine: View {
    let state: SceneChromeState
    let label: TodayLineLabel.Kind
    /// 首跑回填细线填到哪（0…1）；nil 不画线。
    let backfillFill: Double?
    let onSetup: () -> Void
    let onTrialEndingSoon: () -> Void
    /// When the first picture arrives, with a history (`HomeVerdictLine.firstPictureDay`; UI plan lane 3).
    var firstPictureDay: FirstPictureOutlook.FirstPictureDay? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility sizes the label leaves the margin and sits above the sentence in the text column (see `marginLabel`).
    private var stacksLabel: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // `AnyLayout`: the same label and sentence side by side or one above the other, never swapped for new views as
            // the text size changes (see `RowOrColumnLayout`).
            let layout: AnyLayout = stacksLabel
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 0))
            layout {
                marginLabel
                sentence
                    .padding(.leading, stacksLabel ? NotebookMetrics.textLeading : 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let backfillFill {
                BackfillRule(fraction: backfillFill)
                    .frame(height: 2)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .accessibilityHidden(true)
            }
        }
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
    }

    /// 页边栏的小标：59 宽、右对齐，在页边线的位置前 5 pt 收住（D-UI-15 v3：在判词卡片的左栏里）。
    ///
    /// The margin column is a fixed 50 pt, which the label outgrows at the accessibility sizes ("Today" at AX5
    /// is about three times as wide): there the label sits above the sentence in the text column, left-aligned, instead of being
    /// broken inside the margin. The audit, which steps the text size while it checks for clipped text, flagged the label in
    /// the margin ("Now Now", Mac close-outs of 22 and 23 October 2026; a flexible frame on the label made no difference, as the
    /// audit lab found for every text). Below the accessibility sizes nothing moves.
    private var marginLabel: some View {
        Text(labelKey)
            .notebookText(.homeLabel)
            .multilineTextAlignment(stacksLabel ? .leading : .trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: stacksLabel ? nil : NotebookMetrics.marginRuleX - Self.labelGap, alignment: stacksLabel ? .leading : .trailing)
            .padding(.leading, stacksLabel ? NotebookMetrics.textLeading : 0)
            .padding(.trailing, stacksLabel ? 0 : Self.labelGap)
    }

    /// Where the label ends short of the margin rule's place (59 pt): inside the verdict card's left column (16-60 pt, D-UI-15
    /// v3), "Today" ends at 54 pt, as in the mock.
    private static var labelGap: CGFloat { 5 }

    private var labelKey: LocalizedStringKey {
        switch label {
        case .today: "home.today.label.today"
        case .now: "home.today.label.now"
        }
    }

    @ViewBuilder
    private var sentence: some View {
        switch state {
        case .notice(let notice):
            line(Text(notice.key))
        case .setup(let prompt):
            Button(action: onSetup) {
                Text(prompt.key)
            }
            .buttonStyle(.notebookLink(.regular, showsChevron: true))
            .accessibilityHint(Text("scene.setup.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.setupPrompt)
        case .trialEndingSoon:
            Button(action: onTrialEndingSoon) {
                Text("scene.trialEndingSoon")
            }
            .buttonStyle(.notebookLink(.regular, showsChevron: true))
            .accessibilityHint(Text("scene.trialEndingSoon.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.trialEndingSoon)
        case .firstRun(let status):
            line(Text(status.key(firstPictureDay: firstPictureDay)))
                .modifier(BackfillSpokenValue(fraction: backfillFill))
        case .subtitle(let text):
            line(Text(verbatim: text))
                .privacySensitive()
        case .pendingEntitlement, .locked, .empty:
            EmptyView()
        }
    }

    /// The verdict's words; when they change (the evening's subtitle, a new notice) the old ones fade and the new ones settle in.
    private func line(_ text: Text) -> some View {
        text
            .notebookText(.homeVerdict)
            .fixedSize(horizontal: false, vertical: true)
            .changesAsPaper(at: "home.verdict", content: MotionFingerprint.of(String(describing: state)))
    }
}

/// 回填细线的读屏值：三档词（不读百分比，R-P6-4）；没有线时什么也不挂。
private struct BackfillSpokenValue: ViewModifier {
    let fraction: Double?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let fraction {
            content.accessibilityValue(Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: fraction))))
        } else {
            content
        }
    }
}

/// 回填细线：一条 2 pt 的线，填到 `fraction` 的那一段是钢笔蓝，其余是印刷的横线色（样稿 `.prule`；A11 与专注计时同一种形状）。
///
/// `progressInk` and `trackInk`: nil (the default) for the pen and the printed rule, by the appearance, as on paper everywhere.
/// Over a painted picture the scene Home passes the words' ink for both (the track that ink, faint): the pen's marks in the
/// words' column take the painting's ink by daylight (D-UI-17, `SceneHomeSketch.Plan.penTakesWordsInk`; 24 November 2026).
struct BackfillRule: View {
    let fraction: Double
    var progressInk: Color? = nil
    var trackInk: Color? = nil

    var body: some View {
        GeometryReader { proxy in
            let width: CGFloat = proxy.size.width
            let filled: CGFloat = width * CGFloat(min(max(fraction, 0), 1))
            let track: Color = trackInk ?? NotebookColor.rule.color
            let progress: Color = progressInk ?? NotebookColor.pen.color
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(track)
                Rectangle()
                    .fill(progress)
                    .frame(width: filled)
            }
        }
    }
}

// The three sentences below are resources and not `LocalizedStringKey`s, because the scene Home has to measure the words it sets
// (`SceneChromeState.sentence`, `HeadlineBreak`): a `Text` takes them as they are, a `String` looks them up.

extension SceneNotice {
    /// 临时提示的句子。
    var key: LocalizedStringResource {
        switch self {
        case .startFailed: "scene.notice.startFailed"
        case .endFailed: "scene.notice.endFailed"
        case .ratingNotSaved: "scene.notice.ratingNotSaved"
        }
    }
}

extension SetupPrompt {
    /// 需要本人处理的事（钢笔链接的字）。
    var key: LocalizedStringResource {
        switch self {
        case .reconnectWhoop: "scene.setup.reconnectWhoop"
        case .connectWhoop: "scene.setup.connectWhoop"
        case .completeProfileInHealth: "scene.setup.completeProfile"
        }
    }
}

extension FirstRunStatus {
    /// 首跑的那一句（来源中立，R-P6-36）。
    var key: LocalizedStringResource {
        switch self {
        case .fetchingHistory: "scene.firstRun.fetchingHistory"
        case .waitingForFirstScore: "scene.firstRun.waitingForFirstScore"
        }
    }

    /// The sentence when the first day's outlook is known (UI plan lane 3): waiting for the first picture with a history on the
    /// watch, the last page's title ("Your first picture arrives today" or "…tomorrow"); otherwise `key`.
    func key(firstPictureDay: FirstPictureOutlook.FirstPictureDay?) -> LocalizedStringResource {
        guard self == .waitingForFirstScore, let firstPictureDay else { return key }
        switch firstPictureDay {
        case .today: return "onboarding.finale.history.title.today"
        case .tomorrow: return "onboarding.finale.history.title.tomorrow"
        }
    }
}

extension SceneChromeState {
    /// The sentence the scene Home shows for this state, in the app's language; nil where it shows none.
    func sentence(firstPictureDay: FirstPictureOutlook.FirstPictureDay?) -> String? {
        switch self {
        case .notice(let notice): String(localized: notice.key)
        case .setup(let prompt): String(localized: prompt.key)
        case .trialEndingSoon: String(localized: "scene.trialEndingSoon")
        case .firstRun(let status): String(localized: status.key(firstPictureDay: firstPictureDay))
        case .subtitle(let text): text
        case .pendingEntitlement, .locked, .empty: nil
        }
    }
}

#if DEBUG
/// 预览：动作行（today）、系统状态句（now）、首跑带回填细线、要处理的事；浅色与深色各一份。
private struct TodayLinePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            TodayLine(state: .subtitle("A 25-min walk will do"), label: .today, backfillFill: nil, onSetup: {}, onTrialEndingSoon: {})
            TodayLine(state: .subtitle("Waiting on sleep data"), label: .now, backfillFill: nil, onSetup: {}, onTrialEndingSoon: {})
            TodayLine(state: .firstRun(.fetchingHistory), label: .now, backfillFill: 0.45, onSetup: {}, onTrialEndingSoon: {})
            TodayLine(state: .setup(.connectWhoop), label: .now, backfillFill: nil, onSetup: {}, onTrialEndingSoon: {})
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Today line, light") {
    TodayLinePreview()
}

#Preview("Today line, dark") {
    TodayLinePreview()
        .preferredColorScheme(.dark)
}
#endif
