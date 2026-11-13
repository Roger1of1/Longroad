import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The You, today page (the figure's daily age, phase 2, 11 November 2026; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §8; product v3, "A metric's page"). Top to bottom: the plain name with its
/// gloss; the hero card (today's age in words, its one-line reason, and the last seven days as a strip of small heads, each drawn
/// from that day's body with a one-letter label so two ages drawn by the same body can still be told apart, today ringed); "What
/// it means today"; the three parts in plain words as rows (last night's heart, last night's sleep, yesterday's movement: better
/// than, about or below your usual; no numbers); and the method and the data source, folded. No streaks, badges or
/// notifications. The page reads the same model as Home's entry (`HomeReadoutsModel.figureAgePage`), after the week's missing
/// records are written once (`loadDetail(.figureAge)`).
struct FigureAgeDetailPage: View {
    let page: FigureAgePage?
    /// The person's figure family: each day's head is that family's body at the day's age.
    let family: String
    let model: HomeReadoutsModel
    let close: NotebookCloseAction

    var body: some View {
        DetailSheetFrame(mark: .person, label: Text(HomeLayout.Entry.figureAge.labelKey), stamp: nil, close: close,
                         identifier: AccessibilityID.Detail.sheet) {
            VStack(alignment: .leading, spacing: 0) {
                DetailPageHeader(title: Text(HomeLayout.Entry.figureAge.labelKey), gloss: Text("detail.gloss.figureAge"))
                DetailHeroCard(state: state, sub: sub) {
                    if let week = page?.week, !week.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("detail.figureAge.week")
                                .notebookText(.sectionCaption)
                                .fixedSize(horizontal: false, vertical: true)
                            FigureAgeWeekStrip(week: week, family: family)
                        }
                    }
                }
                if let level = page?.today?.level {
                    DetailMeansCard(sentence: Text(Self.meansKey(level)), action: Self.actionKey(level).map { key in Text(key) })
                }
                if let parts = page?.parts, !parts.isEmpty {
                    DetailPiece(seed: DetailPieces.facts, startsWithSection: true) {
                        DetailSection(Text("detail.figureAge.parts")) {
                            DetailRows(rows: parts.map(Self.row))
                        }
                    }
                }
                DetailFoldedCard(
                    sources: model.dataSources(for: .figureAge), showsDataByWhoop: model.showsDataByWhoop(for: .figureAge)
                ) {
                    DetailParagraph(Text("detail.figureAge.how"))
                }
            }
            .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Detail.page(HomeLayout.Entry.figureAge.rawValue)))
        }
    }

    private var state: Text {
        guard let today = page?.today else { return Text("home.figureAge.pending") }
        return Text(ReadoutText.figureAgeTitle(today.level))
    }

    private var sub: Text {
        guard let today = page?.today else { return Text("home.figureAge.pending.context") }
        return Text(ReadoutText.figureAgeReason(today))
    }

    /// One sentence for today's age.
    private static func meansKey(_ level: FigureAgeLevel) -> LocalizedStringKey {
        switch level {
        case .child: "detail.figureAge.means.child"
        case .middle: "detail.figureAge.means.middle"
        case .old: "detail.figureAge.means.old"
        }
    }

    /// What to do with it, in medium weight (an ordinary day needs none).
    private static func actionKey(_ level: FigureAgeLevel) -> LocalizedStringKey? {
        switch level {
        case .child: "detail.figureAge.action.child"
        case .middle: nil
        case .old: "detail.figureAge.action.old"
        }
    }

    /// One part as a row: its name and how it compared, in words.
    private static func row(_ part: FigureAgePage.Part) -> DetailRowItem {
        DetailRowItem(label: Text(FigureAgePartWords.name(part.kind)), value: Text(FigureAgePartWords.comparison(part.comparison)))
    }
}

/// The words for a part and its comparison.
private enum FigureAgePartWords {
    static func name(_ kind: FigureAgePage.PartKind) -> LocalizedStringKey {
        switch kind {
        case .heart: "detail.figureAge.part.heart"
        case .sleep: "detail.figureAge.part.sleep"
        case .movement: "detail.figureAge.part.movement"
        }
    }

    static func comparison(_ comparison: FigureAgePage.Comparison) -> LocalizedStringKey {
        switch comparison {
        case .better: "detail.figureAge.better"
        case .about: "detail.figureAge.about"
        case .below: "detail.figureAge.below"
        }
    }
}

/// The last seven days, oldest first: a small head of the day's body at the day's age (the person's family), a one-letter label
/// under it (C / G / O, 小 / 大 / 老), today ringed in pen; a day without an age shows a dash. Each day is one VoiceOver element
/// ("Today, an old-timer's day").
private struct FigureAgeWeekStrip: View {
    let week: [FigureAgePage.Day]
    let family: String

    @Environment(\.copyLanguage) private var language
    @ScaledMetric(relativeTo: .body) private var headSize: CGFloat = 34

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(week.indices, id: \.self) { index in
                cell(week[index], back: week.count - 1 - index)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(AccessibilityID.Detail.figureAgeDay(index))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Detail.figureAgeWeek)
        .inkWritesOnce(at: "detail.figureAge.week", data: MotionFingerprint.of(week.map { day in String(describing: day.level) }))
    }

    private func cell(_ day: FigureAgePage.Day, back: Int) -> some View {
        VStack(spacing: 4) {
            ZStack {
                if let level = day.level {
                    SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                        .frame(width: headSize, height: headSize)
                } else {
                    Text(verbatim: "–")
                        .notebookText(.secondary)
                        .frame(width: headSize, height: headSize)
                }
                if day.isToday {
                    Circle()
                        .inkStroke(NotebookColor.pen.color, lineWidth: 1.5, beat: .ring)
                        .frame(width: headSize + 10, height: headSize + 10)
                }
            }
            .frame(width: headSize + 12, height: headSize + 12)
            Text(Self.letter(day.level))
                .notebookText(day.isToday ? .link : .secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(day, back: back))
    }

    static func letter(_ level: FigureAgeLevel?) -> LocalizedStringKey {
        switch level {
        case .child?: "detail.figureAge.letter.child"
        case .middle?: "detail.figureAge.letter.middle"
        case .old?: "detail.figureAge.letter.old"
        case nil: "detail.figureAge.letter.none"
        }
    }

    private func spoken(_ day: FigureAgePage.Day, back: Int) -> Text {
        let age: String = day.level.map { SceneVocabulary.figureAgeWord($0, language: language) } ?? ""
        let what: Text = day.level == nil ? Text("detail.figureAge.none") : Text(verbatim: age)
        switch back {
        case 0: return Text("detail.figureAge.day.today \(what)")
        case 1: return Text("detail.figureAge.day.yesterday \(what)")
        default: return Text("detail.figureAge.day.ago \(back) \(what)")
        }
    }
}
