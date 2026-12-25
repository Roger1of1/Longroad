import Foundation
import Testing
import VitalsCore
@testable import Insights

/// LP4 Step C evidence (31 October 2026): the check-in's shadow spirit as stored, and `SpiritShadowEvaluation`'s counts on a
/// synthetic set built to hit every rule once.
@Suite("LP4: the shadow spirit of a check-in and its evaluation")
struct SpiritShadowEvaluationTests {

    typealias Shadow = CheckInExposure.ShadowSpirit

    /// Local 2026-09-25 `hour` (+8 h).
    static func at(_ hour: Double) -> Date { FeelCheckInTests.at(hour: hour) }

    static func shadow(
        _ source: Shadow.Source, _ band: CheckInExposure.Spirit?, value: Int? = nil, observedAt: Date? = nil,
        body: CheckInExposure.Spirit? = nil, rules: Int = 1
    ) -> Shadow {
        Shadow(
            source: source, band: band, value: value, observedAt: observedAt, expiresAt: nil,
            noReport: source == .reported ? nil : .notReported, bodyPrediction: body, rulesVersion: rules
        )
    }

    /// An energy answer at `hour`, its check-in opened 30 s before with the morning-tier spirit `worn` and `shadow`; to the question as it
    /// was asked while the evidence was gathered, which the evaluation is about.
    static func answer(
        _ hour: Double, energy: Int?, worn: CheckInExposure.Spirit? = .steady, shadow: Shadow?, exposed: Bool = true,
        question: CheckInQuestion? = SpiritShadowEvaluation.question, openedAfter: Bool = false
    ) -> FeelCheckIn {
        let recordedAt = at(hour)
        let exposure = CheckInExposure(
            shownAt: recordedAt.addingTimeInterval(openedAfter ? 30 : -30), sky: .cloudy, spirit: worn,
            snapshotGeneratedAt: shadow == nil ? nil : recordedAt.addingTimeInterval(-300), sceneVersion: "3.9.0", shadowSpirit: shadow
        )
        return FeelCheckIn(
            id: "feel.\(Int(recordedAt.timeIntervalSince1970))", recordedAt: recordedAt, timezoneOffset: 8 * 3_600,
            slot: FeelCheckInRules.slot(recordedAt: recordedAt, timezoneOffset: 8 * 3_600), feel: 3, energy: energy, entry: .app,
            feelQuestion: InsightsConstants.CheckIn.feelQuestion, energyQuestion: question, exposure: exposed ? exposure : nil
        )
    }

    /// Every rule once, and seven pairs: two reported, three predicted, one unknown, one more predicted with another worn vector.
    static let synthetic: [FeelCheckIn] = [
        answer(7, energy: nil, shadow: shadow(.predicted, .high, body: .high)),                          // feeling only
        answer(7.5, energy: 4, shadow: nil, exposed: false),                                             // 3: stored before
        answer(8, energy: 3, worn: .steady, shadow: nil),                                                // 3: line art
        answer(8.5, energy: 2, shadow: shadow(.predicted, .high, body: .high),
               question: InsightsConstants.CheckIn.energyQuestion),                                      // 1: as it is asked now (D-UI-25)
        answer(9, energy: 5, worn: .high, shadow: shadow(.predicted, .high, body: .high)),               // pair: predicted, exact
        answer(10, energy: 5, worn: .high, shadow: shadow(.reported, .high, value: 5, observedAt: at(9), body: .high)),
                                                                                                         // pair: reported, exact
        answer(11, energy: 1, shadow: shadow(.reported, .drained, value: 1, observedAt: at(11))),        // 4: the answer itself
        answer(11.5, energy: 2, shadow: shadow(.predicted, .steady, body: .steady), openedAfter: true),  // 4: opened after it
        answer(12, energy: 3, worn: .high, shadow: shadow(.reported, .low, value: 2, observedAt: at(10.5), body: .steady)),
                                                                                                         // pair: reported, +1
        answer(14, energy: 1, worn: .low, shadow: shadow(.predicted, .steady, body: .steady)),           // pair: predicted, −2
        answer(15, energy: 4, shadow: shadow(.predicted, .steady, body: .steady)),                       // 5: corrected at 15:03
        answer(15.05, energy: 3, shadow: shadow(.reported, .high, value: 4, observedAt: at(15), body: .steady)),
                                                                                                         // 5: reads the correction
        answer(16, energy: 2, worn: .steady, shadow: shadow(.predicted, .drained, body: .drained)),      // pair: predicted, +1
        answer(17, energy: 3, shadow: shadow(.predicted, .low, body: .low, rules: 0)),                   // 6: older rules
        answer(18, energy: 3, worn: nil, shadow: shadow(.predicted, .low, body: .low)),                  // 7: no worn vector
        answer(19, energy: 3, worn: .steady, shadow: shadow(.unknown, nil)),                             // pair: unknown (Steady), exact
        answer(20, energy: 4, worn: .low, shadow: shadow(.predicted, .low, body: .low)),                 // pair: predicted, +2
    ]

    @Test("Band mapping (LP4-D5) and the ordinal scale: 1 drained, 2 low, 3 steady, 4–5 high; high 0 … drained 3")
    func bands() {
        #expect((0...6).map { CheckInExposure.Spirit(energy: $0) } == [nil, .drained, .low, .steady, .high, .high, nil])
        #expect(CheckInExposure.Spirit.allCases.map(\.depth) == [0, 1, 2, 3])
        #expect(Self.shadow(.unknown, nil).drawnBand == .steady && Self.shadow(.predicted, .low).drawnBand == .low)
        #expect(SpiritShadowEvaluation.version == "lp4-spirit-shadow 1.0.0")
        #expect(SpiritShadowEvaluation.question == CheckInQuestion(id: "checkIn.energy", version: 1))
        #expect(InsightsConstants.CheckIn.energyQuestion == CheckInQuestion(id: "checkIn.energy", version: 2), "asked in other words since")
        #expect(SpiritShadowEvaluation.correctionWindow == 300 && SpiritShadowEvaluation.readableMinimumPairs == 20)
    }

    @Test("Coding: the shadow round-trips; an exposure stored before it decodes as not recorded and keeps its bytes")
    func coding() throws {
        let full = Shadow(
            source: .predicted, band: .low, value: nil, observedAt: Self.at(13), expiresAt: Self.at(15.5), noReport: .expired,
            lastReportAt: Self.at(9), bodyPrediction: .low, rulesVersion: 1
        )
        for shadow in [full, Self.shadow(.reported, .high, value: 5, observedAt: Self.at(9)), Self.shadow(.unknown, nil)] {
            let checkIn = Self.answer(14, energy: 2, shadow: shadow)
            #expect(try CanonicalJSON.decode(FeelCheckIn.self, from: CanonicalJSON.encode(checkIn)) == checkIn)
        }
        let text = String(decoding: try CanonicalJSON.encode(Self.answer(14, energy: 2, shadow: full)), as: UTF8.self)
        #expect(text.contains(#""shadowSpirit":{"band":"low","bodyPrediction":"low","#))
        #expect(text.contains(#""noReport":"expired""#) && text.contains(#""rulesVersion":1"#) && text.contains(#""source":"predicted""#))
        let unknown = String(decoding: try CanonicalJSON.encode(Self.shadow(.unknown, nil)), as: UTF8.self)
        #expect(!unknown.contains("band") && !unknown.contains("value"), "nil fields write no key")

        // The exposure as the app stored it on 31 October 2026, before the shadow record (sorted keys, seconds since 1970).
        let old = #"{"sceneVersion":"3.9.0","shownAt":1790000000,"sky":"clear","snapshotGeneratedAt":1789999700,"spirit":"high"}"#
        let decoded = try CanonicalJSON.decode(CheckInExposure.self, from: Data(old.utf8))
        #expect(decoded.shadowSpirit == nil && decoded.sky == .clear && decoded.spirit == .high)
        #expect(String(decoding: try CanonicalJSON.encode(decoded), as: UTF8.self) == old)
        #expect(Shadow.Source.allCases.map(\.rawValue) == ["reported", "predicted", "unknown"])
        #expect(Shadow.NoReport.allCases.map(\.rawValue) == ["notReported", "expired", "notAssessed"])
    }

    @Test("Counts on the synthetic set: each rule excludes its answer once; groups, comparator, errors and the confusion table")
    func syntheticCounts() {
        let report = SpiritShadowEvaluation.evaluate(Self.synthetic)
        #expect(report.version == SpiritShadowEvaluation.version)
        #expect(report.checkIns == 17 && report.answers == 15 && report.notCovered == 1)
        #expect(report.notRecorded == 2 && report.lookAhead == 2 && report.corrections == 2)
        #expect(report.otherRules == 1 && report.noComparator == 1 && report.rulesVersion == 1)
        #expect(report.pairs == 7)
        #expect(report.answers == report.notRecorded + report.lookAhead + report.corrections + report.otherRules + report.noComparator + report.pairs)

        let reported = report.result(.reported)
        #expect(reported.pairs == 2 && reported.shadow.exactMatches == 1)
        #expect(reported.shadow.absoluteErrorSum == 1 && reported.shadow.signedErrorSum == 1, "low shown, steady answered: +1")
        #expect(reported.comparator.exactMatches == 1 && reported.comparator.signedErrorSum == -1, "high worn, steady answered: −1")

        let predicted = report.result(.predicted)
        #expect(predicted.pairs == 4 && predicted.shadow.exactMatches == 1)
        #expect(predicted.shadow.absoluteErrorSum == 5 && predicted.shadow.signedErrorSum == 1, "0, −2, +1, +2")
        #expect(predicted.shadow.meanAbsoluteError == 1.25 && predicted.shadow.exactMatchRate == 0.25)
        #expect(predicted.comparator.exactMatches == 1 && predicted.comparator.absoluteErrorSum == 4, "0, −1, −1, +2")
        #expect(predicted.comparator.signedErrorSum == 0 && predicted.comparator.meanAbsoluteError == 1)
        #expect(predicted.shadow.count(shown: .steady, answered: .drained) == 1)
        #expect(predicted.shadow.count(shown: .drained, answered: .low) == 1)
        #expect(predicted.shadow.count(shown: .low, answered: .high) == 1)
        #expect(predicted.shadow.count(shown: .high, answered: .high) == 1)
        #expect(predicted.shadow.confusion.flatMap { $0 }.reduce(0, +) == 4)

        let unknown = report.result(.unknown)
        #expect(unknown.pairs == 1 && unknown.shadow.exactMatches == 1, "unknown draws Steady; 3 answered")
        #expect(unknown.comparator.exactMatches == 1)

        let stepC = report.result(.stepC)
        #expect(stepC.pairs == 7 && stepC.shadow.exactMatches == 3 && stepC.shadow.absoluteErrorSum == 6)
        #expect(stepC.comparator.exactMatches == 3 && stepC.comparator.absoluteErrorSum == 5)
        #expect(stepC.shadow.signedErrorSum == 2 && stepC.comparator.signedErrorSum == -1)
        let body = report.result(.bodyPrediction)
        #expect(body.pairs == 6, "every pair but the unknown one recorded the body's prediction")
        #expect(body.shadow.exactMatches == 3 && body.shadow.absoluteErrorSum == 5, "0, 0, 0, −2, +1, +2")
        #expect(body.shadow.count(shown: .steady, answered: .steady) == 1 && body.shadow.count(shown: .high, answered: .high) == 2)
        #expect(Set(report.groups.map(\.group)) == Set(SpiritShadowEvaluation.Group.allCases))
        #expect(report.groups.allSatisfy { !$0.isReadable && $0.shadow.pairs == $0.comparator.pairs })
    }

    @Test("Determinism: the same report whatever the order of the check-ins; empty input reads as nothing recorded")
    func determinism() {
        let report = SpiritShadowEvaluation.evaluate(Self.synthetic)
        #expect(SpiritShadowEvaluation.evaluate(Self.synthetic.reversed()) == report)
        let shuffled = Self.synthetic.enumerated().sorted { ($0.offset * 7) % 17 < ($1.offset * 7) % 17 }.map(\.element)
        #expect(SpiritShadowEvaluation.evaluate(shuffled) == report)
        let empty = SpiritShadowEvaluation.evaluate([])
        #expect(empty.answers == 0 && empty.pairs == 0 && empty.rulesVersion == nil)
        #expect(empty.groups.map(\.group) == SpiritShadowEvaluation.Group.allCases)
    }

    @Test("Readable from 20 pairs; readings of the newest rules version only are pooled")
    func readableAndRules() {
        let days: [FeelCheckIn] = (0..<20).map { index in
            Self.answer(8 + Double(index) * 0.5, energy: 4, worn: .high, shadow: Self.shadow(.predicted, .high, body: .high))
        }
        let report = SpiritShadowEvaluation.evaluate(days)
        #expect(report.result(.predicted).isReadable && report.result(.stepC).isReadable)
        #expect(!report.result(.reported).isReadable)
        #expect(report.result(.predicted).shadow.exactMatchRate == 1 && report.result(.predicted).comparator.exactMatchRate == 1)

        let newer = days + [Self.answer(19, energy: 2, shadow: Self.shadow(.predicted, .low, body: .low, rules: 2))]
        let pooled = SpiritShadowEvaluation.evaluate(newer)
        #expect(pooled.rulesVersion == 2 && pooled.otherRules == 20 && pooled.pairs == 1)
    }
}
