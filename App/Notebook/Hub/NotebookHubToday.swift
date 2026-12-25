import AppCore
import AppPresentation
import Foundation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// The Today tab of Details: Home's readouts as cards of one anatomy (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.6, 3.10 g and 3.12 h). Each card's first line names the reading and the
/// time it covers ("Recovery · last 7 nights"), which is what makes readings that disagree make sense: a rough night, and a week that is
/// still normal. Until then time labels stood between the cards ("Last night" over a week's recovery) and the cards named the picture's
/// parts. A card is there only if Home's layout has its entry (`HomeLayout.Layout.entries`), and shows what that entry shows, waiting
/// states included; while the readouts are not admitted (`showsValues` false) every card says "Not yet" and stays shut.
///
/// - **Energy, now**: "High energy", until about when, and the rest of the day as a strip of High, Medium and Low.
/// - **Steps, so far today**: the count, about how many by bedtime, and the steps' line with its dashed projection.
/// - **Last night**: the hours asleep, the reason he looks as he does today, and the last seven days as heads.
/// - **Recovery, last 7 nights**: the word, where the week stands against the usual, and the dot in the band. No milliseconds: they are
///   on the page.
/// - **Body age, past months**: the number ("33 yrs"), and how it stands to the real age ("3 years younger than your real age, 36");
///   without a number, what it takes.
struct NotebookHubToday: View {
    let entries: [HomeLayout.Entry]
    let showsValues: Bool
    let readouts: HomeReadouts
    /// The rest of the day's weather (Home's own strip is eight hours).
    let sky: WeatherReadout.State
    let detail: SceneTodayDetail?
    let figureWeek: [FigureAgePage.Day]
    let family: String
    let onOpen: (HomeLayout.Entry) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            if entries.contains(.energy) {
                energyCard
            }
            if entries.contains(.road) {
                stepsCard
            }
            if entries.contains(.figureAge) {
                nightCard
            }
            if entries.contains(.slope) {
                recoveryCard
            }
            if entries.contains(.bodyAge) {
                bodyAgeCard
            }
        }
        .padding(.top, 18)
    }

    private func card<Drawing: View>(
        _ entry: HomeLayout.Entry, face: NotebookHubCardFace, spoken: Text, @ViewBuilder drawing: @escaping () -> Drawing
    ) -> some View {
        NotebookHubCard(
            face: face, spoken: spoken, identifier: AccessibilityID.Notebook.card(entry.rawValue), seed: entry.pieceSeed,
            isEnabled: showsValues, action: { onOpen(entry) }, drawing: drawing
        )
    }

    /// The card of a reading the readouts do not give yet: "Not yet", and it does not open.
    private func notYet(_ entry: HomeLayout.Entry) -> some View {
        pending(entry, headline: Text("home.entry.pending"), sub: nil)
    }

    /// The card's name and time as VoiceOver reads them: "Recovery, last 7 nights".
    private static func spokenName(_ entry: HomeLayout.Entry) -> Text {
        let name: Text = Text(entry.notebookName)
        return entry.notebookTime.map { time in Text("home.notebook.join \(name) \(time)") } ?? name
    }

    /// "Steps, So far today. 6,240 steps. About 9,100 by bedtime".
    private static func spoken(_ entry: HomeLayout.Entry, headline: Text, sub: Text?) -> Text {
        let name: Text = spokenName(entry)
        guard let sub else { return Text("home.notebook.card.a11y.short \(name) \(headline)") }
        return Text("home.notebook.card.a11y \(name) \(headline) \(sub)")
    }

    // MARK: Energy, now

    /// The sky's word, as on Home; the person's own answer only while there is no sky (no sleep record this morning).
    @ViewBuilder
    private var energyCard: some View {
        if !showsValues {
            notYet(.energy)
        } else if case .forecast(let forecast) = sky {
            energyForecast(forecast)
        } else {
            switch readouts.energy {
            case .reading(let reading):
                energyAnswer(reading)
            case .unknown(let lastAnswerAt):
                pending(
                    .energy, headline: Text("home.energy.unknown"), sub: ReadoutText.energyUnknownContext(lastAnswerAt: lastAnswerAt)
                )
            case .waiting:
                pending(.energy, headline: Text("home.entry.pending"), sub: Text("home.energy.wait.context"))
            }
        }
    }

    private func energyForecast(_ forecast: WeatherReadout) -> some View {
        let said: WeatherReadout = forecast.asSaid(at: readouts.now, calendar: calendar)
        let face = NotebookHubCardFace(
            mark: ReadoutText.weatherMark(forecast.current), name: Text(HomeLayout.Entry.energy.notebookName),
            time: HomeLayout.Entry.energy.notebookTime, headline: Text(ReadoutText.energyTitle(forecast.current)),
            sub: ReadoutText.energyUntil(said.title)
        )
        // VoiceOver hears the whole strip, stretch by stretch (the bar itself is hidden from it; outside review A-9).
        let day: Text = ReadoutText.skySpoken(said.strip) ?? ReadoutText.weatherTitle(said.title)
        let spoken: Text = Self.spoken(.energy, headline: day, sub: nil)
        let segments: [StripSegment] = StripSegment.make(forecast, now: readouts.now)
        let start: Date = readouts.now
        let end: Date = forecast.stripEnd
        return card(.energy, face: face, spoken: spoken) {
            if !segments.isEmpty {
                NotebookHubSkyStrip(segments: segments, start: start, end: end)
            }
        }
        .privacySensitive()
    }

    private func energyAnswer(_ reading: SpiritReadout) -> some View {
        let headline: Text = Text(ReadoutText.energyBand(reading.band))
        let sub: Text = ReadoutText.energyContext(reading, at: readouts.now, calendar: calendar) ?? ReadoutText.energyStamp(reading.source)
        let face = NotebookHubCardFace(
            mark: .checkIn, name: Text(HomeLayout.Entry.energy.notebookName), time: HomeLayout.Entry.energy.notebookTime,
            headline: headline, sub: sub
        )
        return card(.energy, face: face, spoken: Self.spoken(.energy, headline: headline, sub: sub)) { EmptyView() }
            .privacySensitive()
    }

    // MARK: Steps, so far today

    @ViewBuilder
    private var stepsCard: some View {
        if !showsValues {
            notYet(.road)
        } else {
            switch readouts.road {
            case .reading(let reading):
                stepsReading(reading)
            case .waiting:
                pending(.road, headline: Text("home.road.wait"), sub: Text("home.road.wait.context"))
            }
        }
    }

    private func stepsReading(_ reading: RoadReadout) -> some View {
        let headline: Text = ReadoutText.steps(reading.steps)
        let sub: Text? = ReadoutText.byBedtime(reading)
        let face = NotebookHubCardFace(
            mark: .todaysRoad, name: Text(HomeLayout.Entry.road.notebookName), time: HomeLayout.Entry.road.notebookTime,
            headline: headline, sub: sub
        )
        let todayDetail: SceneTodayDetail? = detail
        let position: Double = reading.position
        return card(.road, face: face, spoken: Self.spoken(.road, headline: headline, sub: sub)) {
            stepsDrawing(todayDetail, position: position)
        }
    }

    @ViewBuilder
    private func stepsDrawing(_ detail: SceneTodayDetail?, position: Double) -> some View {
        if let detail {
            NotebookHubRoadLine(actual: detail.stepsCurve, projection: detail.stepsProjection, stepCap: detail.stepCap)
        } else {
            RoadMicroMark(position: position)
                .frame(height: 14)
                .accessibilityHidden(true)
        }
    }

    // MARK: Recovery, last 7 nights

    @ViewBuilder
    private var recoveryCard: some View {
        if !showsValues {
            notYet(.slope)
        } else {
            switch readouts.slope {
            case .reading(let reading):
                recoveryReading(reading)
            case .waiting(let wait):
                pending(.slope, headline: Text(ReadoutText.slopeWaitTitle(wait)), sub: nil)
            }
        }
    }

    private func recoveryReading(_ reading: SlopeReadout) -> some View {
        let headline: Text = Text(ReadoutText.recoveryWord(reading.tier))
        let sub: Text? = RecoveryCardNote.make(reading, person: readouts.figureAge).map { note in Text(ReadoutText.recoveryNote(note)) }
        let face = NotebookHubCardFace(
            mark: .slope, name: Text(HomeLayout.Entry.slope.notebookName), time: HomeLayout.Entry.slope.notebookTime,
            headline: headline, sub: sub
        )
        let domain: ClosedRange<Double>? = MicroMarkDomain.range(band: reading.usualRange, value: reading.milliseconds)
        let usual: ClosedRange<Double>? = reading.usualRange
        let milliseconds: Double? = reading.milliseconds
        return card(.slope, face: face, spoken: Self.spoken(.slope, headline: headline, sub: sub)) {
            if let domain {
                NotebookHubUsualLine(domain: domain, band: usual, value: milliseconds)
            }
        }
    }

    // MARK: Last night

    @ViewBuilder
    private var nightCard: some View {
        if !showsValues {
            notYet(.figureAge)
        } else if let slept = readouts.slept {
            nightReading(slept)
        } else if case .reading(let person) = readouts.figureAge {
            // A morning whose hours are not on record: the reason is all there is to say.
            nightCard(headline: Text(ReadoutText.figureAgeReason(person)), sub: nil)
        } else {
            pending(.figureAge, headline: Text("home.figureAge.pending"), sub: Text("home.figureAge.pending.context"))
        }
    }

    private func nightReading(_ slept: DurationParts) -> some View {
        let sub: Text? = NightCardLine.make(person: readouts.figureAge, sleep: readouts.sleep).map { line in
            ReadoutText.nightLine(line, locale: locale)
        }
        return nightCard(headline: Text("home.notebook.night.asleep \(ReadoutText.hours(slept, locale))"), sub: sub)
    }

    private func nightCard(headline: Text, sub: Text?) -> some View {
        let face = NotebookHubCardFace(
            mark: .person, name: Text(HomeLayout.Entry.figureAge.notebookName), headline: headline, sub: sub
        )
        let week: [FigureAgePage.Day] = figureWeek
        let figureFamily: String = family
        return card(.figureAge, face: face, spoken: Self.spoken(.figureAge, headline: headline, sub: sub)) {
            if week.contains(where: { $0.level != nil }) {
                NotebookHubHeads(week: week, family: figureFamily)
            }
        }
        .privacySensitive()
    }

    // MARK: Body age, past months

    @ViewBuilder
    private var bodyAgeCard: some View {
        if !showsValues {
            notYet(.bodyAge)
        } else {
            switch readouts.bodyAge {
            case .released(let figures):
                bodyAgeFigures(figures, isEarly: false)
            case .early(let estimate):
                bodyAgeFigures(estimate.figures, isEarly: true)
            case .waiting(let wait):
                pending(
                    .bodyAge, headline: Text("home.entry.pending"), sub: wait == .notRead ? nil : Text(ReadoutText.bodyAgeWait(wait))
                )
            }
        }
    }

    /// Without a birthday the number is the difference with its sign, and the line leaves the real age out.
    private func bodyAgeFigures(_ figures: BodyAgeFigures, isEarly: Bool) -> some View {
        let number: Text = ReadoutText.bodyAgeNumber(figures)
        let early: Text? = isEarly ? Text("home.bodyAge.earlyEstimate") : nil
        let sub: Text = ReadoutText.bodyAgeLine(figures) ?? ReadoutText.bodyAgeTitle(figures)
        let face = NotebookHubCardFace(
            mark: .heart, name: Text(HomeLayout.Entry.bodyAge.notebookName), time: HomeLayout.Entry.bodyAge.notebookTime,
            headline: number, unit: Text("home.unit.years"), qualifier: early, sub: sub
        )
        // "Body age, past months. 33. 3 years younger than your real age, 36"; "33, Early" while it is one.
        let state: Text = early.map { word in Text("home.notebook.join \(number) \(word)") } ?? number
        return card(.bodyAge, face: face, spoken: Self.spoken(.bodyAge, headline: state, sub: sub)) { EmptyView() }
            .privacySensitive()
    }

    // MARK: Waiting

    private func pending(_ entry: HomeLayout.Entry, headline: Text, sub: Text?) -> some View {
        let face = NotebookHubCardFace(
            mark: entry.mark, name: Text(entry.notebookName), time: entry.notebookTime, headline: headline, sub: sub, isPending: true
        )
        return card(entry, face: face, spoken: Self.spoken(entry, headline: headline, sub: sub)) { EmptyView() }
    }
}

extension HomeLayout.Entry {
    /// The reading's plain name on its card (`ReadoutText.plainName`, the one set).
    var notebookName: LocalizedStringKey {
        ReadoutText.plainName(self)
    }

    /// The time the reading covers, after its name; nil where the name says it ("Last night").
    @MainActor var notebookTime: Text? {
        switch self {
        case .energy, .weather: Text("home.notebook.when.now")
        case .road: Text("home.notebook.when.today")
        case .figureAge: nil
        case .slope: Text("home.notebook.when.nights \(ReadoutConstants.rollingNights)")
        case .bodyAge: Text("home.notebook.when.months")
        }
    }
}
