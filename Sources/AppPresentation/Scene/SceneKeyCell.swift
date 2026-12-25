import Foundation
import Insights
import SceneEngine
import VitalsCore

/// One cell of the key row in the scene Home's foot card (D-UI-25, 25 December 2026; the plan's 3.3 and 3.10 a): a piece of the
/// picture, a small label that names the time it speaks of, and the reading in a word or two. A touch gives the part's answer.
///
/// Pure, from the readouts the picture is drawn from. A cell whose night is not in yet says "Waiting", never yesterday's word; what the
/// person said about their energy this morning needs no night. Recovery says "Waiting" only while last night is on its way: "Learning"
/// until the person's usual is known, "No reading" on a day that gets none (`SlopeReadout.Wait.kind`).
public struct SceneKeyCell: Sendable, Equatable, Identifiable {

    /// The piece of the picture that stands for the reading; nil inside: nothing read, drawn as the picture draws it then.
    public enum Mark: Sendable, Equatable {
        case sky(Weather?)
        case road(SlopeTier?)
        case head(FigureAgeLevel?)
    }

    public let mark: Mark
    /// The small label: what the word under it is about, and when.
    public let label: CatalogLine
    /// A shorter one for a cell the whole label does not fit; nil: the label is the shortest.
    public let shortLabel: CatalogLine?
    public let value: CatalogLine
    /// What a touch on the cell says, and VoiceOver reads after the part's name.
    public let answer: SceneAnswer

    public var id: ScenePart { answer.part }

    /// What VoiceOver and Voice Control call the cell, the same every day: the reading's name. The person's is that of their page. The
    /// small label over their reason is a time ("Yesterday", "This week"), so it is no name, and "Last night", the name of their card in
    /// Details, was wrong on the days the reason is another one.
    public var spokenName: CatalogLine {
        switch id {
        case .sky: CatalogLine("home.notebook.name.energy")
        case .hill: CatalogLine("home.notebook.name.slope")
        case .you: CatalogLine("home.entry.figureAge.label")
        }
    }

    public init(mark: Mark, label: CatalogLine, shortLabel: CatalogLine? = nil, value: CatalogLine, answer: SceneAnswer) {
        self.mark = mark
        self.label = label
        self.shortLabel = shortLabel
        self.value = value
        self.answer = answer
    }

    static let waiting = CatalogLine("scene.key.waiting")

    /// Energy now: the sky's word. Without a forecast the word of the person's own answer while it counts, as Details has it; the sky in
    /// the picture is empty then, and so is the mark.
    public static func sky(_ sky: WeatherReadout.State, spirit: SpiritReadout.State, answer: SceneAnswer) -> SceneKeyCell {
        let weather: Weather? = if case .forecast(let forecast) = sky { forecast.current } else { nil }
        let word: EnergyWord? = weather.map { EnergyWord($0) } ?? EnergyWord(ownAnswer: spirit)
        let value: CatalogLine = switch word {
        case .high?: CatalogLine("scene.key.sky.high")
        case .medium?: CatalogLine("scene.key.sky.medium")
        case .low?: CatalogLine("scene.key.sky.low")
        case nil: waiting
        }
        return SceneKeyCell(mark: .sky(weather), label: CatalogLine("scene.key.sky"), value: value, answer: answer)
    }

    /// The week's recovery: the hill's word.
    public static func hill(_ slope: SlopeReadout.State, answer: SceneAnswer) -> SceneKeyCell {
        let label = CatalogLine("scene.key.hill \(CatalogLine.number)", .count(SceneAnswer.hillNights))
        let short = CatalogLine("scene.key.hill.short")
        let road: SlopeTier?
        let value: CatalogLine
        switch slope {
        case .reading(let reading):
            road = reading.slope
            value = switch reading.tier {
            case .go: CatalogLine("scene.key.hill.good")
            case .steady: CatalogLine("scene.key.hill.normal")
            case .care: CatalogLine("scene.key.hill.low")
            case .recover: CatalogLine("scene.key.hill.veryLow")
            }
        case .waiting(let wait):
            road = nil
            value = switch wait.kind {
            case .waiting: waiting
            case .learning: CatalogLine("scene.key.hill.learning")
            case .noReading: CatalogLine("scene.key.hill.none")
            }
        }
        return SceneKeyCell(mark: .road(road), label: label, shortLabel: short, value: value, answer: answer)
    }

    /// The person: why today looks as it does, under the time the reason is about. The picture shows how; the cell says why.
    public static func you(_ age: FigureAgeReadout.State, answer: SceneAnswer) -> SceneKeyCell {
        guard case .reading(let today) = age else {
            return SceneKeyCell(mark: .head(nil), label: CatalogLine("scene.key.you.lastNight"), value: waiting, answer: answer)
        }
        let time: String = switch today.shownReason {
        case .movement: "scene.key.you.yesterday"
        case .strain: "scene.key.you.thisWeek"
        case .travel, .unwell: "scene.key.you.today"
        case .sleepLength, .nightHeart, .lateBedtime, .usual: "scene.key.you.lastNight"
        }
        let value: String = switch (today.shownReason, today.level) {
        case (.sleepLength, .child): "scene.key.you.sleptMore"
        case (.sleepLength, _): "scene.key.you.sleptLess"
        case (.nightHeart, .child): "scene.key.you.goodRest"
        case (.nightHeart, _): "scene.key.you.poorRest"
        case (.lateBedtime, _): "scene.key.you.lateToBed"
        case (.movement, .child): "scene.key.you.movedMore"
        case (.movement, _): "scene.key.you.movedLess"
        case (.strain, _): "scene.key.you.hardNights"
        case (.travel, _): "scene.key.you.travelling"
        case (.unwell, _): "scene.key.you.unwell"
        case (.usual, .child): "scene.key.you.better"
        case (.usual, .middle): "scene.key.you.asUsual"
        case (.usual, .old): "scene.key.you.worse"
        }
        return SceneKeyCell(mark: .head(today.level), label: CatalogLine(time), value: CatalogLine(value), answer: answer)
    }
}
