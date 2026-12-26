import AppCore
import AppPresentation
import SwiftUI
import VitalsCore

/// 首跑时的详情页（样稿 night-and-home-states 的 `firstSheet`；A11）：还没有已结算的快照时，坡度一页、以及读数还在等的天气与
/// 身体年龄两页是这一页（未结算快照里已有预报、已有早期估计时开它们正常的页，见 `HomeDetailSheet`）——
/// 第一幅山坡什么时候来、为什么现在是「还没有」（不是出错）、正在取回历史（一句话 + 随回填填满的细线，不出数字）、
/// 「What to expect」的时间线、免责一句、这一页的数据来源。今天的路在首跑时照样有步数，用它自己的页。
///
/// On the aged pad (D-UI-15 v3, after the slope page), cards under the header: the headline (the title and why it is "not
/// yet"), the history being fetched while it is, and "What to expect" with the disclaimer under it. The data source sits on the
/// sheet. The page passes no `title` to the frame: the title is on the first card.
///
/// The first day (UI plan lane 3, 21 November 2026): with a history on the watch (`SceneScreenModel.firstPicture`) the page says
/// what the onboarding's last page said, from the same keys: its title and lead, and "What to expect" as today (or tomorrow
/// morning without last night), the second stop (`FinaleHistoryStops.second`) and the months after. Without one, as before.
struct FirstRunDetailPage: View {
    let page: HomeLayout.Entry
    /// 回填细线填到哪（0…1；`SceneScreenModel.backfillFill(under:)`）；不在回填时 nil（不画这一节）。
    let backfillFill: Double?
    /// What the first day holds; nil (or no history): the page as before.
    var firstPicture: FirstPictureOutlook? = nil
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    @Environment(\.copyLanguage) private var language

    var body: some View {
        DetailSheetFrame(
            mark: page.mark, label: Text(page.labelKey), stamp: Text("home.stamp.notYet"), close: close,
            identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DetailPiece(seed: DetailPieces.headline) {
                    DetailPageTitle(title)
                    DetailLead(lead)
                }
                if let backfillFill {
                    DetailPiece(seed: DetailPieces.facts, startsWithSection: true) {
                        DetailSection(Text("scene.firstRun.fetchingHistory")) {
                            BackfillRule(fraction: backfillFill)
                                .frame(height: 2)
                                .accessibilityElement()
                                .accessibilityLabel(Text("scene.firstRun.fetchingHistory"))
                                .accessibilityValue(Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: backfillFill))))
                            DetailParagraph(Text("detail.firstRun.history.body"))
                        }
                    }
                }
                DetailPiece(seed: DetailPieces.chart, startsWithSection: true) {
                    DetailSection(Text("detail.firstRun.when")) {
                        VStack(alignment: .leading, spacing: 0) {
                            if let history {
                                historyRows(history)
                            } else {
                                WhenRow(title: Text("detail.firstRun.when.tomorrow"), detail: Text("detail.firstRun.when.tomorrow.body"), isNext: true)
                                WhenRow(title: Text("detail.firstRun.when.weeks"), detail: Text("detail.firstRun.when.weeks.body"), isNext: false)
                                WhenRow(title: Text("detail.firstRun.when.month"), detail: Text("detail.firstRun.when.month.body"), isNext: false)
                            }
                            WhenRow(title: Text("detail.firstRun.when.months"), detail: Text("detail.firstRun.when.months.body"), isNext: false)
                        }
                    }
                    Text(verbatim: MethodsContent.disclaimer.text(language))
                        .notebookText(.fine)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 20)
                }
                DetailSheetSection {
                    DataSourceSection(rows: model.dataSources(for: page), showsDataByWhoop: model.showsDataByWhoop(for: page))
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(page.rawValue)))
        }
    }

    private var history: FirstPictureOutlook.History? {
        firstPicture?.history
    }

    private var title: Text {
        guard let history else { return Text("detail.firstRun.title") }
        return Text(history.hasLastNight ? "onboarding.finale.history.title.today" : "onboarding.finale.history.title.tomorrow")
    }

    private var lead: Text {
        guard let history else { return Text("detail.firstRun.lead") }
        return Text(FinaleHistoryStops.leadKey(history))
    }

    /// Today (or tomorrow morning without last night), then the second stop the last page had.
    @ViewBuilder
    private func historyRows(_ history: FirstPictureOutlook.History) -> some View {
        if history.hasLastNight {
            WhenRow(title: Text("onboarding.finale.history.today"), detail: Text("detail.firstRun.when.tomorrow.body"), isNext: true)
        } else {
            WhenRow(title: Text("detail.firstRun.when.tomorrow"), detail: Text("onboarding.finale.history.stale.body"), isNext: true)
        }
        let second: OnboardingRoadStop = FinaleHistoryStops.second(history)
        WhenRow(title: second.label, detail: second.sentence, isNext: false)
    }
}

/// 「What to expect」的一行（样稿 `ol.when`）：小型大写的时候 + 一句；下一步点一个钢笔蓝的点。
///
/// The dot leads the row inside the card, in a narrow column every row keeps (D-UI-15 v3: a mark never hangs off a card onto the
/// paper), so the four rows' words stay aligned; it sits on the time's baseline at every text size. A printed rule under each
/// row; the disclaimer follows the last one.
private struct WhenRow: View {
    let title: Text
    let detail: Text
    let isNext: Bool

    /// The dot's diameter and the column it sits in.
    private static let dot: CGFloat = 7
    private static let column: CGFloat = 16

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Circle()
                .fill(NotebookColor.pen.color)
                .frame(width: Self.dot, height: Self.dot)
                .opacity(isNext ? 1 : 0)
                .frame(width: Self.column, alignment: .leading)
                .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.bottom] }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                title
                    .notebookText(isNext ? .penCaption : .sectionCaption)
                detail
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { DetailRuleLine() }
        .accessibilityElement(children: .combine)
    }
}

/// "What do I need?" (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2): the first-run page of the builds that
/// draw the scene Home, cut down to what a person without a picture of their own can act on. Four sentences on one card: a watch worn
/// to sleep, the two things Health has to allow (a night without heart rate never counts, and the line above says only that none was
/// found), what an iPhone alone can do, and how long the hill is a dashed line; and the way to the one thing that may be missing, the
/// Apple Health page in Settings.
///
/// Opened by the link beside "No nights found yet" on the sample day, and by the readings that still wait during a focus session before
/// the first picture (`HomeDetailSheet`; there without the button). The classic Home keeps `FirstRunDetailPage`.
struct FirstRunNeedsPage: View {
    /// Opens the Apple Health page in Settings; nil: no button.
    let checkHealth: (() -> Void)?
    let close: NotebookCloseAction

    /// This card's own, among the sheets' (`NotebookCard`).
    private static let cardSeed: Int = 9

    @Environment(\.notebookMargins) private var margins

    var body: some View {
        DetailSheetFrame(
            label: Text("detail.firstRun.needs"), labelIsHeading: true, close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            NotebookCard(seed: Self.cardSeed, placement: .sheetSpan, top: 4, bottom: 4, endsWithRuledRow: true) {
                RuledRow(mark: .moon, title: Text("detail.firstRun.needs.watch"), showsChevron: false)
                RuledRow(mark: .heart, title: Text("detail.firstRun.needs.heartRate"), showsChevron: false)
                RuledRow(mark: .phone, title: Text("detail.firstRun.needs.iPhoneOnly"), showsChevron: false)
                RuledRow(mark: .slope, title: Text("detail.firstRun.needs.weeks"), showsChevron: false)
            }
            if let checkHealth {
                Button(action: checkHealth) {
                    Text("detail.firstRun.needs.access")
                }
                .buttonStyle(.notebookPrimary)
                .accessibilityIdentifier(AccessibilityID.Sample.checkHealth)
                // Its outline starts where the card does.
                .padding(.leading, -margins.pieceOutset.leading)
                .padding(.top, 18)
            }
        }
        .presentationDetents([.large])
    }
}
