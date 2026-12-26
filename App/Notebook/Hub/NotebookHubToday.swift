import AppCore
import AppPresentation
import Insights
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The Today tab of Details: Home's readouts as cards of one anatomy (`NotebookHubCard`; D-UI-28, 25 December 2026), first the picture's three
/// parts, the sky, the road and the person, then the steps and body age. Each card's first line names the reading and the time it covers, which
/// is what makes readings that disagree make sense: a rough night, and a week that is still normal.
///
/// A card is there only if Home's layout has its entry (`HomeLayout.Layout.entries`), and says what that entry's page says, in a few words
/// (`EnergyPage.cardLine` and its neighbours); while the readouts are not admitted (`showsValues` false) every card says "Not yet" and stays shut.
///
/// - **Energy, now**: "Medium", and what comes next ("Low from about 5:00 PM"); the sky's own piece. On a morning without a forecast, and where
///   they have said something else than the sky shows, the person's own answer, while it counts, and when they gave it.
/// - **Recovery, last 7 nights**: "Low", and "Less rested than usual"; the road he stands on today.
/// - **Last night**: the hours asleep, and those beside the usual, or why he looks as he does; his head.
/// - **Steps, today**: the count, and about how many by bedtime beside the goal; on sand.
/// - **Body age, updated weekly**: the number, and how it stands to the real age; without a number, what it takes; a heart on a pale rose.
struct NotebookHubToday: View {
    let entries: [HomeLayout.Entry]
    let showsValues: Bool
    let readouts: HomeReadouts
    let family: String
    let onOpen: (HomeLayout.Entry) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private static let order: [HomeLayout.Entry] = [.energy, .slope, .figureAge, .road, .bodyAge]

    /// What stands before a card's words.
    private enum Mark {
        case sky(Weather)
        case road(StatusTier)
        case head(FigureAgeLevel)
        case icon(NotebookMark, on: NotebookHubGround)
    }

    /// An icon on its tile, and what the sky's piece keeps clear of the tile's edges.
    private static let iconSide: CGFloat = 29
    private static let skyInset: CGFloat = 5

    /// One card: its mark, its three lines, and its state as VoiceOver says it where the eye has the noun from the card's name.
    private struct Card {
        let mark: Mark
        let face: NotebookHubCardFace
        var spokenState: Text? = nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            ForEach(Self.order.filter { entry in entries.contains(entry) }, id: \.self) { entry in
                view(entry, card(entry))
            }
        }
        .padding(.top, 18)
    }

    private func view(_ entry: HomeLayout.Entry, _ card: Card) -> some View {
        NotebookHubCard(
            face: card.face, spoken: spoken(card), identifier: AccessibilityID.Notebook.card(entry.rawValue), seed: entry.pieceSeed,
            isEnabled: showsValues, action: { onOpen(entry) }
        ) {
            mark(card)
        }
        .privacySensitive()
    }

    @ViewBuilder
    private func mark(_ card: Card) -> some View {
        switch card.mark {
        case .sky(let weather):
            let isNight: Bool = SceneDaylight(at: readouts.now, calendar: calendar).paintsNight
            NotebookHubTile(isNight ? .nightSky : .daySky) {
                SceneSkyStill(weather, isNight: isNight)
                    .padding(Self.skyInset)
            }
        case .road(let tier):
            RecoveryRoadMark(tier: tier, person: readouts.drawnPerson)
        case .head(let level):
            NotebookHubTile(.daySky) { head(level) }
        case .icon(let icon, let ground):
            NotebookHubTile(ground) {
                MarkImage(icon)
                    .frame(width: Self.iconSide, height: Self.iconSide)
                    .foregroundStyle(ground == .missing ? NotebookColor.ink3.color : NotebookColor.ink.color)
            }
        }
    }

    /// His head out of his own drawing, as large as the tile; in the public build, which has no drawings, the figure's own head.
    @ViewBuilder
    private func head(_ level: FigureAgeLevel) -> some View {
        if let portrait = SceneFigurePortrait(level.frameAge, frames: DrawnHome.frames) {
            portrait
        } else {
            SceneFigureHead(figureBody: DrawnFigure.headBody(level: level, family: family))
                .padding(Self.skyInset)
        }
    }

    /// "Steps, today. 6,240 steps. About 9,100 by bedtime, goal 8,000".
    private func spoken(_ card: Card) -> Text {
        let name: Text = card.face.name
        let state: Text = card.spokenState ?? card.face.state
        guard let line = card.face.line else { return Text("home.notebook.card.a11y.short \(name) \(state)") }
        return Text("home.notebook.card.a11y \(name) \(state) \(line)")
    }

    // MARK: The cards

    private func card(_ entry: HomeLayout.Entry) -> Card {
        guard showsValues else { return pending(entry, state: Text("home.entry.pending")) }
        return switch entry {
        case .energy, .weather: energy
        case .slope: recovery
        case .figureAge: lastNight
        case .road: steps
        case .bodyAge: bodyAge
        }
    }

    /// A reading that is not there yet: its icon, and what is missing or what fills it in.
    private func pending(_ entry: HomeLayout.Entry, state: Text, line: Text? = nil) -> Card {
        let icon: NotebookMark = entry == .road ? .steps : entry.mark
        let face = NotebookHubCardFace(name: entry.cardName, state: state, line: line, isPending: true)
        return Card(mark: .icon(icon, on: .missing), face: face)
    }

    private func words(_ line: CatalogLine?) -> Text? {
        line.map { line in Text(verbatim: line.words(locale)) }
    }

    /// The age today's person has by the morning's record, whose head the card "Last night" shows; nil on a day without one.
    private var person: FigureAgeLevel? {
        if case .reading(let today) = readouts.figureAge { return today.level }
        return nil
    }

    private var energy: Card {
        let name: Text = HomeLayout.Entry.energy.cardName
        let line: CatalogLine? = EnergyPage.cardLine(sky: readouts.weather, spirit: readouts.energy, at: readouts.now, calendar: calendar)
        if case .forecast(let forecast) = readouts.weather, EnergyPage.ownWord(sky: readouts.weather, spirit: readouts.energy) == nil {
            let state: Text = Text(ReadoutText.weatherWord(forecast.current))
            return Card(mark: .sky(forecast.current), face: NotebookHubCardFace(name: name, state: state, line: words(line)))
        }
        switch readouts.energy {
        case .reading(let reading):
            let state: Text = Text(ReadoutText.energyLevel(EnergyWord(reading.ownBand)))
            return Card(mark: .icon(.checkIn, on: .daySky), face: NotebookHubCardFace(name: name, state: state, line: words(line)))
        case .unknown(let lastAnswerAt):
            return pending(.energy, state: Text("home.energy.unknown"), line: ReadoutText.energyUnknownContext(lastAnswerAt: lastAnswerAt))
        case .waiting:
            return pending(.energy, state: Text("home.entry.pending"), line: Text("scene.answer.you.waiting"))
        }
    }

    private var recovery: Card {
        switch readouts.slope {
        case .reading(let reading):
            let line: Text? = words(RecoveryPage.cardLine(reading, percent: readouts.recoveryPercent))
            let state: Text = Text(ReadoutText.recoveryWord(reading.tier))
            return Card(
                mark: .road(reading.tier), face: NotebookHubCardFace(name: HomeLayout.Entry.slope.cardName, state: state, line: line)
            )
        case .waiting(let wait):
            return pending(.slope, state: Text(ReadoutText.slopeWaitTitle(wait)), line: ReadoutText.slopeWaitReason(wait).map { reason in Text(reason) })
        }
    }

    private var lastNight: Card {
        let line: Text? = words(YouPage.cardLine(
            person: readouts.figureAge, mark: readouts.unwellMark, slept: readouts.slept, sleep: readouts.sleep
        ))
        let mark: Mark = person.map { level in Mark.head(level) } ?? .icon(.person, on: .daySky)
        let name: Text = HomeLayout.Entry.figureAge.cardName
        if let slept = readouts.slept {
            let state: Text = Text("home.notebook.night.asleep \(slept.words(locale))")
            let spoken: Text = Text("home.notebook.night.asleep \(slept.spoken(locale))")
            return Card(mark: mark, face: NotebookHubCardFace(name: name, state: state, line: line), spokenState: spoken)
        }
        // A morning whose hours are not on record: why he looks as he does is all there is to say.
        if let line { return Card(mark: mark, face: NotebookHubCardFace(name: name, state: line)) }
        return pending(.figureAge, state: Text("home.entry.pending"), line: Text("scene.answer.you.waiting"))
    }

    private var steps: Card {
        guard case .reading(let today) = readouts.road else {
            return pending(.road, state: Text("detail.road.answer.none"))
        }
        let line: Text? = words(StepsPage.cardLine(today, goal: StepsPage.goal(ageYears: readouts.actualAge)))
        let state: Text = Text(today.steps, format: .number)
        return Card(
            mark: .icon(.steps, on: .sand), face: NotebookHubCardFace(name: HomeLayout.Entry.road.cardName, state: state, line: line),
            spokenState: ReadoutText.steps(today.steps)
        )
    }

    private var bodyAge: Card {
        switch readouts.bodyAge {
        case .released(let figures): bodyAgeFigures(figures, isEarly: false)
        case .early(let estimate): bodyAgeFigures(estimate.figures, isEarly: true)
        case .waiting(let wait):
            pending(.bodyAge, state: Text("home.entry.pending"), line: ReadoutText.bodyAgeNeeds(wait).map { need in Text(need) })
        }
    }

    /// Without a birthday there is no age to print, only the difference, and it says itself.
    private func bodyAgeFigures(_ figures: BodyAgeFigures, isEarly: Bool) -> Card {
        let name: Text = HomeLayout.Entry.bodyAge.cardName
        let early: Text? = isEarly ? Text("home.bodyAge.earlyEstimate") : nil
        let line: Text? = ReadoutText.bodyAgeLine(figures)
        let state: Text = line == nil ? ReadoutText.bodyAgeTitle(figures) : ReadoutText.bodyAgeNumber(figures)
        // "37, Early" while it is one.
        let spoken: Text? = early.map { word in Text("home.notebook.join \(state) \(word)") }
        return Card(
            mark: .icon(.heart, on: .rose), face: NotebookHubCardFace(name: name, state: state, qualifier: early, line: line), spokenState: spoken
        )
    }
}

extension HomeLayout.Entry {
    /// The first line of the reading's card in Details: its name with the time it covers; "Last night" says both.
    @MainActor var cardName: Text {
        switch self {
        case .energy, .weather: Text("home.notebook.card.energy")
        case .slope: Text("home.notebook.card.slope \(ReadoutConstants.rollingNights)")
        case .figureAge: Text(ReadoutText.plainName(self))
        case .road: Text("home.notebook.card.road")
        case .bodyAge: Text("home.notebook.card.bodyAge")
        }
    }
}
