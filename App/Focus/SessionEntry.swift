import AppCore
import AppPresentation
import FocusSession
import SwiftUI
import VitalsCore

/// 首页的会话条目（D-UI-10 第 23 条；样稿 focus-and-feeling 的 `.session`）：专注时多出来的一条记录，顶替坡度与身体年龄（`HomeLayout`）。
/// 与读数条目同一种版面：页边图标（读书是打开的书、走动是走路的人、运动是跑步的人），小型大写的段名 + 这一段从几点起，一句白话，
/// 量值行的位置换成计时的形状（`SessionTimers`），下面一行说接下来做什么（读段之后要走几分钟是计划、不是计时，可以出数）。
/// The progress word ("Just started / Halfway through / Almost done") is not printed since 28 November 2026 (Roger, the UI text
/// audit's L13: the filling page is the progress): it is the timer shape's VoiceOver value ("Reading progress, Halfway through").
/// 走动段另有分段自评（`WalkBreakRating`）；运动另有一句「照常在手表上开始锻炼」（只在夜间来源是 WHOOP 时提 WHOOP，D-UI-10 第 9 条）。
///
/// - 不是按钮、没有箭头：结束在页脚的「End focus」（同一个位置，A1）。
/// - 读屏：容器 `focus.panel` 包住各部分（UI 测试的锚点，与旧的会话面板同一个标识）；计时形状是一个元素，读这一段的名字与三档词
///   （`focus.progress`，A2：不出数字）。
/// - 锁定时进行中的会话照样显示（R-P6-9），可结束、可自评。
/// - On Home's cards (D-UI-15 v3; 28 October 2026). On the open Home the entry is a part of the verdict card (`.inVerdictCard`),
///   under the verdict and the summary: one printed rule above it parts the two, as on the detail cards, and none below it (the
///   Notes toggle or the card's edge follows). On the locked Home, which has no verdict card, it is a card of its own
///   (`.ownCard`), between the same edges as Home's other cards. Its icon sits in the card's left column either way.
struct SessionEntry: View {
    /// Where the entry sits (see above).
    enum Placement {
        case inVerdictCard
        case ownCard
    }

    let panel: FocusPanelState
    let now: Date
    /// 夜间来源是 WHOOP（运动那一句才提 WHOOP；只戴 Apple Watch 的人屏上不出现 WHOOP）。
    let mentionsWhoop: Bool
    /// 这一段走动里已经点过的分段自评（点过之后只留一行「Noted …」）。
    let noted: NotedSegment?
    /// Focus's first-use lines (U-10, `SceneScreenModel.showsFocusFirstUse`): under the title the sentence, closing the entry the
    /// fine line, until a walk has begun once.
    var firstUse: Bool = false
    var placement: Placement = .inVerdictCard
    /// The timer shape and its spoken progress word move on with the clock, every second (false: they stand at `now`, as in
    /// previews).
    var ticks: Bool = true
    let onRateSegment: (SegmentRatingPrompt, SelfRating) -> Void

    /// The entry's own card on the locked Home (a seed no other Home card uses).
    private static let pieceSeed: Int = 5

    @Environment(\.copyLanguage) private var language
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.entryIcon

    /// How far through its stretch the session is at `date` (the timer shape and its spoken progress word read it).
    private func fraction(at date: Date) -> Double {
        FocusPanelState.fraction(of: panel.progress.interval, at: date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            eyebrow
                .padding(.leading, NotebookMetrics.textLeading)
            titleRow
            if firstUse {
                Text("focus.firstUse.body")
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.top, 2)
                    .accessibilityIdentifier(AccessibilityID.Focus.firstUse)
            }
            VStack(alignment: .leading, spacing: 8) {
                // Only the timer shape and its spoken progress word ride the second (UI review U5, 8 November 2026): the rest of
                // the entry and of Home's text changes with the stretch, on Home's text schedule (`HomeTextSchedule`).
                if ticks {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        ticking(at: max(AppClock.shown(context.date), now))
                    }
                } else {
                    ticking(at: now)
                }
                extra
                if firstUse {
                    Text("focus.firstUse.fine")
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, NotebookMetrics.textLeading)
        }
        .padding(.top, 13)
        .padding(.bottom, 14)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SessionEntryCard(placement: placement, seed: Self.pieceSeed))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Focus.panel)
    }

    /// 段名（后端词，按 app 语言）+「Since 10:02 AM」（这一段的起点；运动是会话的起点）。
    private var eyebrow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(verbatim: panel.progress.title(language))
                .notebookText(.sectionCaption)
            Text("focus.session.since \(panel.progress.interval.lowerBound, format: .dateTime.hour().minute())")
                .notebookText(.stamp)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// 页边图标 + 那一句（与读数条目的标题行同一种排法）。
    private var titleRow: some View {
        HStack(alignment: .center, spacing: 0) {
            // In the verdict card's left column (16-60 pt, D-UI-15 v3), as the Notes entries' icons.
            MarkImage(mark)
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(NotebookColor.ink.color)
                .frame(width: NotebookMetrics.pieceColumnWidth)
                .padding(.leading, NotebookMetrics.pieceInset)
            Text(titleKey)
                .notebookText(.entrySentence)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, NotebookMetrics.textGap)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The timer shape and the next step at `date`, 8 pt apart. The shape is one VoiceOver element: the stretch's name and the
    /// progress word as its value (L13: the word is no longer printed; D-UI-9's words, "the same words spoken").
    private func ticking(at date: Date) -> some View {
        let fraction: Double = fraction(at: date)
        let bucket: ProgressBucket = ProgressBucket.bucket(fraction: fraction)
        return VStack(alignment: .leading, spacing: 8) {
            timer(fraction: fraction)
                .padding(.top, 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(progressLabelKey))
                .accessibilityValue(Text(QualitativeProgressValue.key(for: bucket)))
                .accessibilityIdentifier(AccessibilityID.Focus.progress)
            nextStep
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func timer(fraction: Double) -> some View {
        switch panel.progress.stage {
        case .reading: PageTimer(fraction: fraction)
        case .walking: RoadTimer(fraction: fraction)
        case .exercising: TrailTimer(fraction: fraction)
        }
    }

    /// What the timer shape is called to VoiceOver, by the stretch (the Live Activity's own words, `WidgetCopy.readingProgress`).
    private var progressLabelKey: LocalizedStringKey {
        switch panel.progress.stage {
        case .reading: "focus.progress.reading.a11y"
        case .walking: "focus.progress.walk.a11y"
        case .exercising: "focus.progress.exercise.a11y"
        }
    }

    /// 接下来做什么（读段：「Then walk 5 min」；走动段：「Then back to the book」；运动没有），可折行。It stood after the progress
    /// word, behind a "· ", until 28 November 2026; it now stands alone under the shape.
    @ViewBuilder
    private var nextStep: some View {
        switch panel.progress.stage {
        case .reading:
            if let minutes = panel.nextWalkMinutes {
                Text("focus.reading.next \(minutes)")
            }
        case .walking:
            Text("focus.walk.next")
        case .exercising:
            EmptyView()
        }
    }

    @ViewBuilder
    private var extra: some View {
        switch panel.progress.stage {
        case .reading:
            EmptyView()
        case .walking:
            if let prompt = panel.segmentRating {
                WalkBreakRating(prompt: prompt, onRate: onRateSegment)
                    .padding(.top, 10)
            } else if let noted, noted.walk == panel.progress.interval {
                NotedSegmentRow(rating: noted.rating)
                    .padding(.top, 2)
            }
        case .exercising:
            Text(exerciseHintKey)
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var mark: NotebookMark {
        switch panel.progress.stage {
        case .reading: .focus
        case .walking: .walk
        case .exercising: .run
        }
    }

    /// 运动那一句：夜间来源是 WHOOP 时说「手表或 WHOOP」，否则只说手表。
    private var exerciseHintKey: LocalizedStringKey {
        if mentionsWhoop {
            "focus.exercise.hint.whoop"
        } else {
            "focus.exercise.hint"
        }
    }

    private var titleKey: LocalizedStringKey {
        switch panel.progress.stage {
        case .reading: "focus.reading.title"
        case .walking: "focus.walk.title"
        case .exercising: "focus.exercise.title"
        }
    }
}

/// How the session entry meets its card: in the verdict card, a printed rule above it (from the text column to 16 pt inside the
/// card, the verdict card's own text edge); on its own card, the card (16 pt inside the screen's edges, the text 16 pt inside it).
private struct SessionEntryCard: ViewModifier {
    let placement: SessionEntry.Placement
    let seed: Int

    @ViewBuilder
    func body(content: Content) -> some View {
        switch placement {
        case .inVerdictCard:
            content
                .overlay(alignment: .top) {
                    NotebookRule()
                }
        case .ownCard:
            content
                .padding(.trailing, NotebookMetrics.pieceTextInset)
                .notebookPiece(seed: seed, outset: NotebookMetrics.homePieceOutset)
        }
    }
}

/// 这一段走动里点过的分段自评（视图状态，不存盘）：哪一段走动（`SessionProgress.interval`）、点的是哪一个小人。
/// 只在同一段走动里显示「Noted …」那一行；下一段走动重新问（模型按读段收起点过的那一条，`SceneScreenModel.panel(at:under:)`）。
struct NotedSegment: Equatable {
    let walk: ClosedRange<Date>
    let rating: SelfRating
}

#if DEBUG
/// 预览：读段（之后走 5 分钟）、走动段（要自评）、走动段（点过了）、运动，each on its own card (the locked Home's placement);
/// 浅色与深色各一份。
private struct SessionEntryPreview: View {
    private static let start = Date(timeIntervalSinceReferenceDate: 812_000_000)

    private static func panel(_ stage: SessionProgress.Stage, minutes: Double, elapsed: Double, rating: Bool = false) -> FocusPanelState {
        let interval: ClosedRange<Date> = start...start.addingTimeInterval(minutes * 60)
        let fraction: Double = elapsed / minutes
        return FocusPanelState(
            progress: SessionProgress(stage: stage, interval: interval, countsDown: stage == .reading),
            bucket: ProgressBucket.bucket(fraction: fraction),
            segmentRating: rating ? SegmentRatingPrompt(sessionID: UUID(), readingIndex: 0) : nil,
            nextWalkMinutes: stage == .reading ? 5 : nil
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: NotebookMetrics.pieceSpacing) {
                SessionEntry(
                    panel: Self.panel(.reading, minutes: 40, elapsed: 22), now: Self.start.addingTimeInterval(22 * 60),
                    mentionsWhoop: false, noted: nil, placement: .ownCard, ticks: false, onRateSegment: { _, _ in }
                )
                SessionEntry(
                    panel: Self.panel(.walking, minutes: 5, elapsed: 2, rating: true), now: Self.start.addingTimeInterval(2 * 60),
                    mentionsWhoop: false, noted: nil, placement: .ownCard, ticks: false, onRateSegment: { _, _ in }
                )
                SessionEntry(
                    panel: Self.panel(.walking, minutes: 5, elapsed: 4), now: Self.start.addingTimeInterval(4 * 60),
                    mentionsWhoop: false,
                    noted: SelfRating(rawValue: 4).map { NotedSegment(walk: Self.start...Self.start.addingTimeInterval(300), rating: $0) },
                    placement: .ownCard, ticks: false, onRateSegment: { _, _ in }
                )
                SessionEntry(
                    panel: Self.panel(.exercising, minutes: 180, elapsed: 19), now: Self.start.addingTimeInterval(19 * 60),
                    mentionsWhoop: true, noted: nil, placement: .ownCard, ticks: false, onRateSegment: { _, _ in }
                )
            }
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Session entry, light") {
    SessionEntryPreview()
}

#Preview("Session entry, dark") {
    SessionEntryPreview()
        .preferredColorScheme(.dark)
}
#endif
