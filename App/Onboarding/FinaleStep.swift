import AppPresentation
import Ingestion
import ModelEngine
import SwiftUI

/// 引导的最后一页「It takes a few weeks to learn what's normal for you」（Field Notebook 样稿 first-launch 第 10 页；阶段 6 第 3.2 节第八步；规格 14 冷启动、10.6 免责）：
/// 一条路的时间线（`OnboardingRoadTimeline`：页边栏里一条虚线的路，每一站一个圆点，「明早」那一站是钢笔蓝的实心点，旁边一处铅笔旁注「See you then」）——
///
/// 1. 明天早上（印明天的日期）：第一张画随明早的数据到（来源中立，R-P6-36：等的是数据，不是某块表的打分）。
/// 2. 前几周（校准期间）：坡保持虚线，小人路上的位置从第一天起跟着步数（9 November 2026: the figure is in color with any data of the day）。
/// 3. 大约一个月后（印「after N nights」，N 取 SWC 带建立要的夜数 `EngineParameters.SWC.establishmentWindowCycles`，不写死）：坡度按你自己的常态画。
/// 4. 之后几个月（数据够了之后）：身体年龄先给早期估计、随数据变稳（A10；A4 之后不再点小人看年龄行），更慢的变化再往后看得出。
///
/// 然后是「Wellness reference」的页边注（`WellnessDisclaimer`：句子是 `MethodsContent.disclaimer`，全目录唯一可以说 medical 的地方）。
/// 页脚「Get started」（`OnboardingModel.finish`，只调一次）。
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): the road on one card (its stops ruled between them, the road in the card's left
/// column), the wellness reference on a second, 12 pt under it.
///
/// The first day (UI plan lane 3, 21 November 2026; `docs/reviews/2026-11-21-ui-plan-first-day.md`, mock
/// `docs/specs/ui-mocks/first-day/`): the page follows the first day's outlook (`OnboardingModel.firstPicture`, read while the page
/// is on screen by `followFirstPicture()`). No history: the page above, unchanged. Checking: the same page, its first stop saying
/// that earlier nights are being looked for. A history: the same label, cards and button, its own title and lead, and three stops:
/// today (reading the last 90 days with the backfill's rule, then read) or, without a scored last night, tomorrow morning; when
/// the slope follows the person's own normal (`FirstPictureOutlook.SecondStop`); and the months after. From one form to another
/// the title block and the road change as paper (`changesAsPaper`, as Home's verdict does: the old words fold, the new ones
/// settle 4 pt; a fade with Reduce Motion, nothing in the still mode); the first stop keeps its place.
struct FinaleStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext


    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.finale.label"), identifier: AccessibilityID.Onboarding.step("finale")) {
            OnboardingTitle(title: title, lead: lead, focus: context.titleFocus)
                .changesAsPaper(at: "onboarding.finale.title", content: formFingerprint)
            NotebookCard(seed: 2, top: 6, bottom: 4) {
                OnboardingRoadTimeline(stops: stops)
                    .changesAsPaper(at: "onboarding.finale.road", content: formFingerprint)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.finaleForm(formName))
            }
            .padding(.top, NotebookMetrics.onboardingCardLead)
            NotebookCard(seed: 5, top: 14, bottom: 16) {
                WellnessDisclaimer(label: Text("onboarding.finale.disclaimer.label"))
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
        } foot: {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "onboarding.finale.getStarted")
            }
        }
        .task {
            await model.followFirstPicture()
        }
    }

    /// What changes the page's words in place (`changesAsPaper`, the motion language's "words change as paper"): the form, the
    /// second stop and whether the reading is done; not the reading rule's fill, which moves on its own.
    private var formFingerprint: Int {
        let history: FirstPictureOutlook.History? = model.firstPicture.history
        let read: Bool = history?.reading == .done
        return MotionFingerprint.of("\(formName)|\(String(describing: history?.second))|\(read)")
    }

    /// The form's name for the UI tests (`AccessibilityID.Onboarding.finaleForm`).
    private var formName: String {
        switch model.firstPicture {
        case .checking: "checking"
        case .noHistory: "noHistory"
        case .history(let history):
            switch history.lastNight {
            case .scored: "today"
            case .incomplete: "incomplete"
            case .none: "tomorrow"
            }
        }
    }

    private var title: Text {
        guard let history = model.firstPicture.history else { return Text("onboarding.finale.title") }
        return Text(history.hasLastNight ? "onboarding.finale.history.title.today" : "onboarding.finale.history.title.tomorrow")
    }

    private var lead: Text {
        guard let history = model.firstPicture.history else { return Text("onboarding.finale.lead") }
        return Text(FinaleHistoryStops.leadKey(history))
    }

    private var stops: [OnboardingRoadStop] {
        if let history = model.firstPicture.history {
            return FinaleHistoryStops.stops(history, today: todayStamp, tomorrow: tomorrowStamp)
        }
        return firstWeeksStops(checking: model.firstPicture == .checking)
    }

    /// The page without a history (today's), its first stop saying "Looking for earlier nights." while checking.
    private func firstWeeksStops(checking: Bool) -> [OnboardingRoadStop] {
        let firstSentence: Text = checking ? Text("onboarding.finale.checking") : Text("onboarding.finale.tomorrow.body")
        return [
            OnboardingRoadStop(
                label: Text("onboarding.finale.tomorrow.title"),
                stamp: tomorrowStamp,
                sentence: firstSentence,
                note: Text("onboarding.finale.note")
            ),
            OnboardingRoadStop(
                label: Text("onboarding.finale.weeks.title"),
                stamp: Text("onboarding.finale.weeks.stamp"),
                sentence: Text("onboarding.finale.weeks.body"),
                note: nil
            ),
            OnboardingRoadStop(
                label: Text("onboarding.finale.month.title"),
                stamp: Text("onboarding.finale.month.stamp \(EngineParameters.SWC.establishmentWindowCycles)"),
                sentence: Text("onboarding.finale.month.body"),
                note: nil
            ),
            OnboardingRoadStop(
                label: Text("onboarding.finale.later.title"),
                stamp: Text("onboarding.finale.later.stamp"),
                sentence: Text("onboarding.finale.later.body"),
                note: nil
            ),
        ]
    }

    /// 明天的日期（样稿「Fri, Oct 10」），按界面语言的缩写星期、月与日印。
    private var tomorrowStamp: Text? {
        guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: AppClock.now()) else { return nil }
        return Text(tomorrow, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// Today's date, as the tomorrow stamp prints it.
    private var todayStamp: Text {
        Text(AppClock.now(), format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

/// The last page's stops with a history (UI plan lane 3): the first stop (today, reading or read; or tomorrow morning without last
/// night), the second by `FirstPictureOutlook.SecondStop`, and the months after. Home's first-run page says the same second stop
/// (`FirstRunDetailPage`), from the same keys.
enum FinaleHistoryStops {

    /// The lead by last night: on record ("Your watch already has a record…"), incomplete ("…but last night's isn't complete…")
    /// or none ("…but none from last night…").
    static func leadKey(_ history: FirstPictureOutlook.History) -> LocalizedStringKey {
        switch history.lastNight {
        case .scored: "onboarding.finale.history.lead.today"
        case .incomplete: "onboarding.finale.history.lead.incomplete"
        case .none: "onboarding.finale.history.lead.tomorrow"
        }
    }

    static func stops(_ history: FirstPictureOutlook.History, today: Text, tomorrow: Text?) -> [OnboardingRoadStop] {
        [first(history, today: today, tomorrow: tomorrow), second(history), later]
    }

    static func first(_ history: FirstPictureOutlook.History, today: Text, tomorrow: Text?) -> OnboardingRoadStop {
        guard history.hasLastNight else {
            return OnboardingRoadStop(
                label: Text("onboarding.finale.tomorrow.title"), stamp: tomorrow,
                sentence: Text("onboarding.finale.history.stale.body"), note: Text("onboarding.finale.note")
            )
        }
        let days: Int = BackfillPlanner.windowDays
        switch history.reading {
        case .inProgress(let fill):
            return OnboardingRoadStop(
                label: Text("onboarding.finale.history.today"), stamp: today,
                sentence: Text("onboarding.finale.history.reading \(days)"), note: Text("onboarding.finale.history.inAMoment"),
                fill: fill
            )
        case .done:
            return OnboardingRoadStop(
                label: Text("onboarding.finale.history.today"), stamp: today,
                sentence: Text("onboarding.finale.history.read \(days)"), note: Text("onboarding.finale.history.allSet")
            )
        }
    }

    /// The second stop. "From the first picture" only when the band is expected on the first picture's day without last night
    /// (`FirstPictureOutlook` judges it for tonight's day then; lead's review A); a count keeps its count, "When enough" its words.
    static func second(_ history: FirstPictureOutlook.History) -> OnboardingRoadStop {
        let nights: Int = history.scoredNights
        switch history.second {
        case .ownNormal:
            let label: LocalizedStringKey = history.hasLastNight
                ? "onboarding.finale.history.fromToday" : "onboarding.finale.history.fromFirstPicture"
            return OnboardingRoadStop(
                label: Text(label), stamp: Text("onboarding.finale.history.onRecord \(nights)"),
                sentence: Text("onboarding.finale.history.ownNormal"), note: nil
            )
        case .nightsToGo(let count):
            return OnboardingRoadStop(
                label: Text("onboarding.finale.history.togo \(count)"), stamp: Text("onboarding.finale.history.soFar \(nights)"),
                sentence: Text("onboarding.finale.history.togo.body"), note: nil
            )
        case .whenEnough:
            return OnboardingRoadStop(
                label: Text("onboarding.finale.history.enough"), stamp: Text("onboarding.finale.history.soFar \(nights)"),
                sentence: Text("onboarding.finale.history.enough.body"), note: nil
            )
        }
    }

    /// The page's last stop, as it is without a history.
    static let later = OnboardingRoadStop(
        label: Text("onboarding.finale.later.title"),
        stamp: Text("onboarding.finale.later.stamp"),
        sentence: Text("onboarding.finale.later.body"),
        note: nil
    )
}

/// 时间线上的一站：小型大写的「什么时候」+ 一个小注，下面一句「那时会看到什么」，可带一处铅笔旁注（挂在句子右边，见 `RoadStopSentence`）。
/// `fill`: the reading's rule under the sentence (the first day's first stop while the history is read; UI plan lane 3), 0…1.
struct OnboardingRoadStop {
    let label: Text
    let stamp: Text?
    let sentence: Text
    let note: Text?
    var fill: Double? = nil
}

/// 路的时间线（样稿 `.road`）：页边栏正中一条 1.5 pt 的虚线（最淡的墨，2.5 实 3.5 空）从第一站的点连到最后一站的点；每站一个 11 pt 的圆点
///（第一站「明早」是钢笔蓝的实心点、标签也是钢笔蓝，其余是空心的圈），正文列里是标签、小注与一句话。Printed rules run between the
/// stops only: the timeline sits on a card (`FinaleStep`), whose edge closes it above and below.
/// 读屏每站当一句读；整条是一个容器。
struct OnboardingRoadTimeline: View {
    let stops: [OnboardingRoadStop]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(stops.indices, id: \.self) { index in
                RoadStopRow(
                    stop: stops[index],
                    isNow: index == 0,
                    hasRoadBefore: index > 0,
                    hasRoadAfter: index < stops.count - 1
                )
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// 时间线的一行。
private struct RoadStopRow: View {
    let stop: OnboardingRoadStop
    let isNow: Bool
    let hasRoadBefore: Bool
    let hasRoadAfter: Bool

    /// 圆点中心离行顶的距离（行顶空 10，点的上沿再下 3，点半径 5.5）。
    private static let dotCenter: CGFloat = 18.5

    /// On a card the margin column starts at the card's edge (`SurfaceMarginRow`); the road follows the dots into it.
    @Environment(\.notebookCardEdges) private var cardEdges

    /// Where the margin column starts: 0 on the pad, the card's edge on a card (as `SurfaceMarginRow` places the dot).
    private var columnInset: CGFloat {
        min(max(cardEdges?.leading ?? 0, 0), NotebookMetrics.pieceInset)
    }

    var body: some View {
        SurfaceMarginRow(alignment: .top) {
            RoadDot(isNow: isNow)
                .padding(.top, Self.dotCenter - 5.5)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                // `LabelStampLayout`: the stamp follows the label, or goes under it when both do not fit, so the label is
                // never squeezed (see the layout).
                LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
                    stop.label
                        .notebookText(.sectionCaption, color: isNow ? .pen : nil)
                        .fixedSize(horizontal: false, vertical: true)
                    if let stamp = stop.stamp {
                        stamp
                            .notebookText(.stamp)
                    }
                }
                RoadStopSentence(sentence: stop.sentence, note: stop.note)
                if let fill = stop.fill {
                    ReadingRule(fraction: fill)
                        .padding(.top, 4)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 12)
            .padding(.trailing, 16)
            .accessibilityElement(children: .combine)
        }
        .background(alignment: .topLeading) {
            RoadSegment(dotCenter: Self.dotCenter, startsAtTop: hasRoadBefore, endsAtBottom: hasRoadAfter)
                .stroke(NotebookColor.ink3.color, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 3.5]))
                .frame(width: NotebookMetrics.marginColumn - columnInset)
                .padding(.leading, columnInset)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .top) {
            if hasRoadBefore {
                NotebookRule()
            }
        }
    }
}

/// The reading's rule under the first stop (UI plan lane 3): the backfill's rule as Home draws it (`BackfillRule`, 2 pt, the pen
/// over the printed rule), the stop's width. In the stop's one VoiceOver element its three words follow the sentence
/// (`QualitativeProgressValue`), never a number.
private struct ReadingRule: View {
    let fraction: Double

    var body: some View {
        BackfillRule(fraction: fraction)
            .frame(height: 2)
            .accessibilityElement()
            .accessibilityValue(Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: fraction))))
    }
}

/// 一站的那句话，带铅笔旁注时旁注挂在句子右边（样稿 `.pencil`：右上、逆时针转 4°）。旁注占自己的一栏，句子在左边折行，两者不叠：
/// 第一站的句子要说「明早的数据」，比样稿那句长，叠上去会压字。无障碍字号下旁注改到句子下面（一栏放不下）。
private struct RoadStopSentence: View {
    let sentence: Text
    let note: Text?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let note {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    sentenceText
                    OnboardingPencilNote(text: note)
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    sentenceText
                        .frame(maxWidth: .infinity, alignment: .leading)
                    OnboardingPencilNote(text: note)
                        .padding(.top, 4)
                }
            }
        } else {
            sentenceText
        }
    }

    private var sentenceText: some View {
        sentence
            .notebookText(.body)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 一站的圆点：「明早」是钢笔蓝的实心点（外面一圈卡片的白把虚线让开），其余是 1.5 pt 最淡的墨的圈、里面是卡片的白（the dots sit on
/// the road's card, `piece`）。装饰，读屏不读。
private struct RoadDot: View {
    let isNow: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(NotebookColor.piece.color)
                .frame(width: 15, height: 15)
            Circle()
                .fill(isNow ? NotebookColor.pen.color : NotebookColor.piece.color)
                .frame(width: 11, height: 11)
            if !isNow {
                Circle()
                    .strokeBorder(NotebookColor.ink3.color, lineWidth: 1.5)
                    .frame(width: 11, height: 11)
            }
        }
        .frame(width: 11, height: 11)
        .accessibilityHidden(true)
    }
}

/// 一行里的那一段路：页边栏正中一条竖线，从行顶（不是第一站时）或圆点中心，到行底（不是最后一站时）或圆点中心。
private struct RoadSegment: Shape {
    let dotCenter: CGFloat
    let startsAtTop: Bool
    let endsAtBottom: Bool

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let x: CGFloat = rect.midX
        let top: CGFloat = startsAtTop ? rect.minY : rect.minY + dotCenter
        let bottom: CGFloat = endsAtBottom ? rect.maxY : rect.minY + dotCenter
        guard bottom > top else { return path }
        path.move(to: CGPoint(x: x, y: top))
        path.addLine(to: CGPoint(x: x, y: bottom))
        return path
    }
}

#if DEBUG
/// 预览：四站的时间线与免责（样例字，不是文案）；浅色与深色各一份。
private struct RoadTimelinePreview: View {
    private let stops: [OnboardingRoadStop] = [
        OnboardingRoadStop(label: Text(verbatim: "Tomorrow morning"), stamp: Text(verbatim: "Fri, Oct 10"),
                 sentence: Text(verbatim: "Your first picture arrives after tomorrow morning’s data."), note: Text(verbatim: "see you then")),
        OnboardingRoadStop(label: Text(verbatim: "The first few weeks"), stamp: Text(verbatim: "while calibrating"),
                 sentence: Text(verbatim: "The slope stays dashed while Longroad calibrates."), note: nil),
        OnboardingRoadStop(label: Text(verbatim: "After about a month"), stamp: Text(verbatim: "after 28 nights"),
                 sentence: Text(verbatim: "The slope follows your own normal."), note: nil),
        OnboardingRoadStop(label: Text(verbatim: "The months after"), stamp: Text(verbatim: "with enough data"),
                 sentence: Text(verbatim: "Body age starts as an early estimate."), note: nil),
    ]

    var body: some View {
        ScrollView {
            NotebookCard(seed: 2, top: 6, bottom: 4) {
                OnboardingRoadTimeline(stops: stops)
            }
            .padding(.top, 24)
        }
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Road timeline, light") {
    RoadTimelinePreview()
}

#Preview("Road timeline, dark") {
    RoadTimelinePreview()
        .preferredColorScheme(.dark)
}
#endif
