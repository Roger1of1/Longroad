import AppPresentation
import Foundation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The page You today (the person in the picture; phase 2, 11 November 2026, design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §8; the words of D-UI-25, 25 December 2026). Top to bottom: how the person looks today and
/// the reason, with last night's hours beside the usual where the day is about them; the hero card (what draws a kid and what an old
/// person, over the last seven days as heads, each a button that says that day's reason in one line under the strip); last night and
/// yesterday against the usual, in numbers where both are known; what to do with it, where there is something to do; and the method and
/// the data source, folded. No streaks, badges or notifications. The page reads the same model as Home's entry
/// (`HomeReadoutsModel.figureAgePage`), after the week's missing records are written once (`loadDetail(.figureAge)`).
///
/// Never an age (the plan's 2.2): "age", "younger" and "older" belong to body age, and the folded method says how the two differ.
struct FigureAgeDetailPage: View {
    let page: FigureAgePage?
    let readouts: HomeReadouts
    let model: HomeReadoutsModel
    let drawn: SceneSnapshot?
    /// The person's figure family: each day's head is that family's body at the day's level.
    let family: String
    let close: NotebookCloseAction

    @Environment(\.locale) private var locale

    var body: some View {
        DetailSheetFrame(
            mark: .person, label: Text(HomeLayout.Entry.figureAge.labelKey), stamp: Text(HomeLayout.Entry.figureAge.notebookName),
            close: close, identifier: AccessibilityID.Detail.sheet
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DetailPageHeader(state: state, line: line)
                if let week = page?.week, week.contains(where: { $0.recorded != nil }) {
                    DetailHeroCard {
                        FigureAgeWeek(week: week, family: family)
                    }
                }
                if !rows.isEmpty {
                    DetailPiece(seed: DetailPieces.facts, startsWithSection: true) {
                        DetailSection(Text("detail.figureAge.parts")) {
                            DetailRows(rows: rows)
                            if namesTheHeart {
                                Text("detail.heart.calm")
                                    .notebookText(.fine)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.bottom, 4)
                            }
                        }
                    }
                }
                if let today = page?.today, let advice = Self.advice(today) {
                    DetailMeansCard(advice.sentence, reason: advice.note)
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

    // MARK: - The head

    private var state: Text {
        guard let today = page?.today else { return Text("home.figureAge.pending") }
        return Text(ReadoutText.figureAgeTitle(today.level))
    }

    /// "You slept 5 h 50. Your usual is 7 h 36." where the day is about its hours (`NightCardLine`, as on the card), else the reason.
    private var line: Text {
        guard let today = page?.today else { return Text("home.figureAge.pending.context") }
        if let sleep = readouts.sleep, let night = NightCardLine.make(person: .reading(today), sleep: sleep), night != .reason(today) {
            return Text("detail.figureAge.slept \(ReadoutText.hours(sleep.slept, locale)) \(ReadoutText.hours(sleep.usual, locale))")
        }
        return Text(ReadoutText.figureAgeReason(today))
    }

    // MARK: - Against the usual

    /// Sleep, the day before and the heart, in that order, so that the line about the heart stands under it.
    private var rows: [DetailRowItem] {
        let parts: [FigureAgePage.Part] = page?.parts ?? []
        return [FigureAgePage.PartKind.sleep, .movement, .heart].compactMap { kind in
            parts.first { $0.kind == kind }.map(row)
        }
    }

    /// One part: last night's number beside the usual where both are known, else how it compared, in words.
    private func row(_ part: FigureAgePage.Part) -> DetailRowItem {
        switch part.kind {
        case .sleep:
            let window: Text? = model.sleepWindow(drawn: drawn).map { window in
                Text("detail.span \(ReadoutText.time(window.lowerBound)) \(ReadoutText.time(window.upperBound))")
            }
            let hours: Text? = readouts.sleep.map { sleep in
                Text("detail.figureAge.usually \(ReadoutText.hours(sleep.slept, locale)) \(ReadoutText.hours(sleep.usual, locale))")
            }
            return DetailRowItem(label: Text("detail.figureAge.part.sleep"), value: hours ?? Text(Self.comparison(part)), note: window)
        case .movement:
            let steps: Text? = model.stepsAgainstUsual(drawn: drawn).map(Self.usually)
            return DetailRowItem(label: Text("detail.figureAge.part.movement"), value: steps ?? Text(Self.comparison(part)))
        case .heart:
            guard let heart else {
                return DetailRowItem(label: Text("detail.figureAge.part.heart"), value: Text(Self.comparison(part)))
            }
            return DetailRowItem(label: Text("detail.slope.fact.sleepingHR"), value: Self.usually(heart))
        }
    }

    private var heart: AgainstUsual? { model.heartAgainstUsual(drawn: drawn) }

    /// The heart's row gives a number, or says that last night was less calm: then what moves it, and that it is no health check, stands
    /// under it.
    private var namesTheHeart: Bool {
        guard let part = page?.parts.first(where: { $0.kind == .heart }) else { return false }
        return heart != nil || part.comparison == .below
    }

    /// "4,210, usually 7,900".
    private static func usually(_ pair: AgainstUsual) -> Text {
        Text("detail.figureAge.usually \(Text(pair.value, format: .number)) \(Text(pair.usual, format: .number))")
    }

    private static func comparison(_ part: FigureAgePage.Part) -> LocalizedStringKey {
        switch (part.kind, part.comparison) {
        case (.heart, .better): "detail.figureAge.compare.calmer"
        case (.heart, .below): "detail.figureAge.compare.lessCalm"
        case (.sleep, .better): "detail.figureAge.compare.better"
        case (.sleep, .below): "detail.figureAge.compare.worse"
        case (.movement, .better): "detail.figureAge.compare.more"
        case (.movement, .below): "detail.figureAge.compare.less"
        case (_, .about): "detail.figureAge.compare.about"
        }
    }

    // MARK: - What it means

    /// What to do with it. An ordinary day needs nothing, and a travel day is not compared. On a day that looks old it says first what could
    /// change it, then that it does not last; a mark the person set themselves lasts until they take it off.
    private static func advice(_ today: FigureAgeReadout) -> (sentence: Text, note: Text?)? {
        let freshStart = Text("detail.figureAge.action.freshStart")
        switch (today.level, today.shownReason) {
        case (.child, _): return (Text("detail.figureAge.action.child"), nil)
        case (.middle, _): return nil
        case (.old, .movement): return (Text("detail.figureAge.action.walk"), freshStart)
        case (.old, .strain): return (freshStart, nil)
        case (.old, .unwell): return (Text("detail.figureAge.action.unwell"), nil)
        case (.old, _): return (Text("detail.figureAge.action.old"), freshStart)
        }
    }
}

/// The last seven days with what they mean: what draws a kid and what an old person, the heads, and the reason of the one that was
/// touched ("Tuesday: you slept less"). Nothing is chosen until then; a second touch takes the line away again.
private struct FigureAgeWeek: View {
    let week: [FigureAgePage.Day]
    let family: String

    @State private var chosen: LocalDay?
    @Environment(\.calendar) private var calendar
    @Environment(\.notebookMotion) private var motion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("detail.gloss.figureAge")
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            FigureAgeWeekStrip(week: week, family: family, chosen: chosen, onChoose: choose)
            if let day = week.first(where: { $0.day == chosen }) {
                ReadoutText.dayReason(day, calendar: calendar)
                    .notebookText(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.Detail.figureAgeDayReason)
                    .transition(.opacity)
            }
        }
        .choiceFeedback(chosen)
    }

    private func choose(_ day: FigureAgePage.Day) {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            chosen = chosen == day.day ? nil : day.day
        }
    }
}

/// The last seven days, oldest first: a small head of the person's figure at that day's level, the weekday's letter under it, today ringed in
/// pen; a day without a record shows a dash. Each day is a button; VoiceOver reads its day, how the person looked and why ("Tuesday: you slept
/// less. Looking old"), so nothing there has to be opened first.
///
/// The days share the card's width in equal columns (`DayStripLayout`): each head as large as the text size asks (34 pt at the
/// default size, scaled as body) or the column less its ring's room, whichever is smaller (`DayStripFit.headSide` states the
/// rule; the head's square frame follows it), down to `smallestHead`; past that, or when the letters are wider than a seventh
/// of the line, the days take two rows, four over three. Until 30 November 2026 every head kept its size in a 46-pt cell, so the seven took
/// 322 pt at the default size in a 298-pt column on a 402-pt phone (the page was drawn 24 pt wider than the screen, half of it past each
/// edge, in the Mac round's screenshots) and 826 pt at AX5; Roger, on Beta 2233.2: the page ran off the right edge of his phone.
private struct FigureAgeWeekStrip: View {
    let week: [FigureAgePage.Day]
    let family: String
    let chosen: LocalDay?
    let onChoose: (FigureAgePage.Day) -> Void

    @Environment(\.calendar) private var calendar
    @ScaledMetric(relativeTo: .body) private var headSize: CGFloat = 34

    /// Today's ring is the head and 10 pt, its stroke 1.5: the column keeps 6 pt a side for it.
    private static let ringRoom: CGFloat = 12
    /// The smallest head drawn in one row: on a 320-pt layout the seven columns leave 18.9 pt.
    private static let smallestHead: CGFloat = 18
    /// The paper either side of a day's letter.
    private static let letterInset: CGFloat = 2
    /// The strip reaches this far into the card's margins, which makes each day a 44 pt target on a 402 pt phone.
    private static let reach: CGFloat = 5

    var body: some View {
        DayStripLayout(minimumColumn: Self.smallestHead + Self.ringRoom, rowSpacing: 10) {
            ForEach(week.indices, id: \.self) { index in
                cell(week[index])
                    .accessibilityIdentifier(AccessibilityID.Detail.figureAgeDay(index))
            }
        }
        .padding(.horizontal, -Self.reach)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("detail.figureAge.week"))
        .accessibilityIdentifier(AccessibilityID.Detail.figureAgeWeek)
        .inkWritesOnce(at: "detail.figureAge.week", data: MotionFingerprint.of(week.map { day in String(describing: day.level) }))
    }

    private func cell(_ day: FigureAgePage.Day) -> some View {
        let isChosen: Bool = day.day == chosen
        return Button {
            onChoose(day)
        } label: {
            VStack(spacing: 4) {
                head(day)
                letter(day)
                    .notebookText(day.isToday ? .link : .secondary)
                    .fixedSize()
                    .padding(.horizontal, Self.letterInset)
            }
            .padding(.bottom, 4)
            .background {
                if isChosen {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(NotebookColor.penWash.color)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReadoutText.dayReason(day, calendar: calendar))
        .accessibilityValue(day.level.map { level in Text(ReadoutText.figureAgeLook(level)) } ?? Text(verbatim: ""))
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    /// A square as wide as the column allows less the ring's room, up to `headSize`, with the head (or a dash) on it.
    private func head(_ day: FigureAgePage.Day) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: headSize)
            .overlay {
                if let level = day.level {
                    SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                } else {
                    Text(verbatim: "–")
                        .notebookText(.secondary)
                        .fixedSize()
                }
            }
            .overlay {
                if day.isToday {
                    Circle()
                        .inkStroke(NotebookColor.pen.color, lineWidth: 1.5, beat: .ring)
                        .padding(-5)
                }
            }
            .padding(Self.ringRoom / 2)
    }

    /// The weekday the person woke on, in one letter ("T", "二").
    private func letter(_ day: FigureAgePage.Day) -> Text {
        day.wakeDay.startDate(in: calendar).map { date in Text(date, format: .dateTime.weekday(.narrow)) } ?? Text(verbatim: "–")
    }
}
