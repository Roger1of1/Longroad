import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// What the day's sentence asks for travels beside the sentence (SceneEngine 3.15.0, D-UI-25): from the inputs into the picture, through
/// the snapshot and the day's expansion with the evening's change of line, and it is written only when there is one.
@Suite("The day's advice beside its sentence (3.15.0)")
struct AdviceSceneTests {

    private static let morning = "Walk 25 min today"
    private static let evening = "In bed by 11 PM"
    private static let walk = DayAdvice.walk(minutes: 25)
    private static let bed = DayAdvice.bedtime(minuteOfDay: 23 * 60)

    /// The fixture's composition with this line and advice.
    private static func composed(_ subtitle: String, _ advice: DayAdvice?) -> SceneParameters {
        let i = SceneFixtures.inputs()
        return SceneComposer.compose(SceneInputs(
            facts: i.facts, ladder: i.ladder, stepsNow: i.stepsNow, stepRatePerMinute120: i.stepRatePerMinute120, activity: i.activity,
            exerciseRecovery: i.exerciseRecovery, weather: i.weather, body: i.body, session: i.session, subtitle: subtitle, now: i.now,
            habitualBedtime: i.habitualBedtime, advice: advice
        ))
    }

    private static func snapshot(_ base: SceneParameters, evening subtitle: String?, _ advice: DayAdvice?) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: GoldenDay.at(day: 0, hour: 9), weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: GoldenDay.at(day: 0, hour: 20), ageLineUntil: nil, eveningSubtitle: subtitle, eveningAdvice: advice
        )
    }

    private static func at(_ hour: Double, _ snapshot: SceneSnapshot) -> SceneParameters {
        SceneTimelineBuilder.parameters(at: GoldenDay.at(day: 0, hour: hour), snapshot: snapshot)
    }

    @Test("The picture carries the advice of its sentence, and never one without a sentence")
    func besideItsSentence() {
        #expect(Self.composed(Self.morning, Self.walk).advice == Self.walk)
        #expect(Self.composed("Reconnect WHOOP", nil).advice == nil)
        #expect(Self.composed("", Self.walk).advice == nil)
        // Nothing else moves with it.
        let with: SceneParameters = Self.composed(Self.morning, Self.walk)
        let without: SceneParameters = Self.composed(Self.morning, nil)
        #expect(with.replacing(
            weather: with.weather, posture: with.posture, position: with.position, projectedPosition: with.projectedPosition,
            subtitle: with.subtitle, advice: nil, spirit: with.spirit, spiritReading: with.spiritReading, recovering: with.recovering
        ) == without)
    }

    @Test("From 20:00 the words and the advice change together: another line, no line, or the morning's line kept")
    func eveningChangesBoth() {
        let base: SceneParameters = Self.composed(Self.morning, Self.walk)
        let replaced: SceneSnapshot = Self.snapshot(base, evening: Self.evening, Self.bed)
        #expect(Self.at(19.9, replaced).advice == Self.walk && Self.at(19.9, replaced).subtitle == Self.morning)
        #expect(Self.at(20, replaced).advice == Self.bed && Self.at(20, replaced).subtitle == Self.evening)

        let cleared: SceneSnapshot = Self.snapshot(base, evening: "", nil)
        #expect(Self.at(20, cleared).advice == nil && Self.at(20, cleared).subtitle == "")

        let kept: SceneSnapshot = Self.snapshot(base, evening: nil, nil)
        #expect(Self.at(20, kept).advice == Self.walk && Self.at(20, kept).subtitle == Self.morning)

        // An evening line whose kind is not known keeps its own words: never the morning's advice beside the evening's sentence.
        let unknown: SceneSnapshot = Self.snapshot(base, evening: Self.evening, nil)
        #expect(Self.at(20, unknown).advice == nil && Self.at(20, unknown).subtitle == Self.evening)
    }

    @Test("Written only when there is one: without it a picture and a snapshot encode as before; with it they come back whole")
    func encoding() throws {
        let plain: SceneSnapshot = Self.snapshot(Self.composed(Self.morning, nil), evening: nil, nil)
        let text = String(decoding: try SceneSnapshotCodec.encode(plain), as: UTF8.self)
        #expect(!text.contains("advice") && !text.contains("eveningAdvice"), "\(text)")
        #expect(try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(plain)) == plain)

        let full: SceneSnapshot = Self.snapshot(Self.composed(Self.morning, Self.walk), evening: Self.evening, Self.bed)
        let back: SceneSnapshot = try SceneSnapshotCodec.decode(SceneSnapshotCodec.encode(full))
        #expect(back == full && back.base.advice == Self.walk && back.eveningAdvice == Self.bed)
        #expect(full.replacing(base: full.base, ageLineUntil: GoldenDay.at(day: 0, hour: 10)).eveningAdvice == Self.bed)

        let inputs = SceneInputs(
            facts: SceneFixtures.inputs().facts, ladder: SceneFixtures.inputs().ladder, stepsNow: nil, stepRatePerMinute120: nil,
            activity: SceneFixtures.sedentaryActivity(), exerciseRecovery: 0, weather: .clear, body: SceneFixtures.bodyState(), session: nil,
            subtitle: Self.morning, now: SceneFixtures.now, habitualBedtime: nil, advice: Self.walk
        )
        #expect(try CanonicalJSON.decode(SceneInputs.self, from: CanonicalJSON.encode(inputs)) == inputs)
    }

    @Test("Another advice under the same words is another picture for the widget's reload; the walk by day and the missing mark keep it")
    func carriedByEveryCopy() {
        let base: SceneParameters = Self.composed(Self.morning, Self.walk)
        let walking: SceneParameters = base.replacing(posture: .standing).walkingByDay(focusActive: false)
        #expect(walking.advice == Self.walk)
        #expect(base.replacing(position: base.position, projectedPosition: 0.9).withoutProjectedPosition.advice == Self.walk)

        let first: SceneSnapshot = Self.snapshot(base, evening: "", nil)
        let other: SceneSnapshot = Self.snapshot(Self.composed(Self.morning, .walk(minutes: 30)), evening: "", nil)
        let window: (Date, Date) = (GoldenDay.at(day: 0, hour: 9), GoldenDay.at(day: 0, hour: 23))
        #expect(SceneTimelineComparison.drawsSame(first, first, from: window.0, until: window.1, positionTolerance: 0.01))
        #expect(!SceneTimelineComparison.drawsSame(first, other, from: window.0, until: window.1, positionTolerance: 0.01))
    }

    @Test("Without the mark ahead of him everything else stays, his own place included")
    func withoutTheMark() {
        let marked: SceneParameters = Self.composed(Self.morning, Self.walk).replacing(position: 0.4, projectedPosition: 0.7)
        let bare: SceneParameters = marked.withoutProjectedPosition
        #expect(bare.projectedPosition == nil && bare.position == 0.4)
        #expect(bare.replacing(position: 0.4, projectedPosition: 0.7) == marked)
        #expect(bare.withoutProjectedPosition == bare)
    }
}
