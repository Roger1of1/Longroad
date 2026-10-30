import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 已上屏的判定粘住（Task 19，裁定 R-P7-3）。
@Suite("ReportStickiness：上过屏的显示档粘住，修正与升版只追加修订")
struct ReportStickinessTests {

    typealias F = ReportFixtures

    private let first = F.report(tier: .above)
    /// 第一份（Go）画上屏的记号。
    private var shown: ReportShown { ReportShown(reportGeneratedAt: first.generatedAt, displayTier: .go) }
    private var later: Date { first.generatedAt.addingTimeInterval(3_600) }

    @Test("粘性：上屏后修正档变 → 显示档不变、revision 记新档（WHOOP 事后重算 → whoopRescored）；其余字段取新的")
    func correctionAfterShownSticks() throws {
        let corrected = F.report(tier: .below, kind: .corrected, generatedAt: later)
        let resolved = ReportStickiness.resolve(new: corrected, previous: [first], shown: shown)
        let readiness = try #require(resolved.readiness)
        #expect(readiness.displayTier == .go)
        #expect(readiness.sustainedTier == .care)
        #expect(resolved.revision == ReportRevision(shownTier: .go, recomputedTier: .care, reason: .whoopRescored, at: later))
        #expect(resolved.generatedAt == later && resolved.settlementKind == .corrected && resolved.coverage == corrected.coverage)
    }

    @Test("粘性：没上过屏（系统状态句占位 / 从没画过）→ 直接替换，不记修订")
    func notShownIsReplaced() {
        let corrected = F.report(tier: .below, kind: .corrected, generatedAt: later)
        #expect(ReportStickiness.resolve(new: corrected, previous: [first], shown: nil) == corrected)
        // 临时结算的虚线占位没有档，场景不记记号（`DailyReportLog.markShown` 对没有档的报告不写）→ 没有记号 = 没画过档。
        let provisional = DailyReportBuilder.build(F.inputs(kind: .provisional, recovery: F.recovery(scored: false)))
        let final = F.report(tier: .above, generatedAt: later)
        #expect(ReportStickiness.resolve(new: final, previous: [provisional], shown: nil) == final)
    }

    @Test("粘性：上过屏、新算的档相同 → 取新报告、不记修订；迟到的数据改了档 → inputsLate")
    func sameTierOrLateInputs() {
        let same = F.report(tier: .above, generatedAt: later)
        #expect(ReportStickiness.resolve(new: same, previous: [first], shown: shown) == same)
        let late = F.report(tier: .within, generatedAt: later)
        #expect(ReportStickiness.resolve(new: late, previous: [first], shown: shown).revision?.reason == .inputsLate)
    }

    @Test("粘性：锚点按记号的 reportGeneratedAt 认（容差 1 ms），不按时刻先后猜——记号指向较早的一份时，较晚的一份在不在都一样")
    func anchorByMark() throws {
        // 较早的 A（Care）上过屏；较晚的 B（Go）没上过屏；再算出 C（Steady）→ 显示档保持 A 的 Care，不是 B 的 Go。
        let a = F.report(tier: .below)
        let b = F.report(tier: .above, generatedAt: later)
        let c = F.report(tier: .within, generatedAt: later.addingTimeInterval(60))
        let mark = ReportShown(reportGeneratedAt: a.generatedAt.addingTimeInterval(0.000_4), displayTier: .care)
        let resolved = ReportStickiness.resolve(new: c, previous: [a, b], shown: mark)
        #expect(resolved.displayTier == .care)
        #expect(resolved.revision?.shownTier == .care && resolved.revision?.recomputedTier == .steady)
        #expect(ReportStickiness.anchor(for: mark, in: [a, b]) == a)
        // 记号指向的那份不在了、新算的也没有档 → 按记号的档画，不画虚线。
        let unscorable = DailyReportBuilder.build(F.inputs(recovery: F.recovery(scored: false), generatedAt: later))
        let orphan = ReportStickiness.resolve(new: unscorable, previous: [], shown: mark)
        #expect(orphan.displayTier == .care && !orphan.haze.isFull && orphan.confidence == .low)
    }

    @Test("粘性：升版之后同一周期再按当前版本结算，对照的仍是上屏那份的版本，修订原因保持 engineUpgraded")
    func upgradeRevisionPersists() {
        let upgraded = EngineVersions(model: "2.12.0", age: "3.3.0", scene: "3.3.0", action: "", insights: Insights.version)
        let recomputed = ReportStickiness.resolve(new: F.report(tier: .within, generatedAt: later, versions: upgraded), previous: [first], shown: shown)
        #expect(recomputed.revision?.reason == .engineUpgraded)
        let again = F.report(tier: .below, kind: .corrected, generatedAt: later.addingTimeInterval(600), versions: upgraded)
        let resolved = ReportStickiness.resolve(new: again, previous: [first, recomputed], shown: shown)
        #expect(resolved.displayTier == .go)
        #expect(resolved.revision == ReportRevision(shownTier: .go, recomputedTier: .care, reason: .engineUpgraded, at: again.generatedAt))
        // 同一版本、档也相同的再结算也带着升版修订（上屏那份仍是旧版本算的）。
        let same = F.report(tier: .above, generatedAt: later.addingTimeInterval(1_200), versions: upgraded)
        #expect(ReportStickiness.resolve(new: same, previous: [first, recomputed, resolved], shown: shown).revision?.reason == .engineUpgraded)
    }

    @Test("粘性：锚点是上屏时最新的一份；之后多次修正都对照它（多次修正显示档始终是首次上屏的）")
    func anchorIsTheShownOne() {
        let second = ReportStickiness.resolve(new: F.report(tier: .below, generatedAt: later), previous: [first], shown: shown)
        let third = ReportStickiness.resolve(
            new: F.report(tier: .within, generatedAt: later.addingTimeInterval(60)), previous: [first, second], shown: shown
        )
        #expect(third.displayTier == .go)
        #expect(third.revision?.shownTier == .go && third.revision?.recomputedTier == .steady)
    }

    @Test("粘性：新算的报告没有档了（haze 变全）→ 准备度、haze、置信都保持上屏的，修订记新档 nil")
    func hazeFullRecomputeKeepsShown() {
        let unscorable = DailyReportBuilder.build(F.inputs(kind: .corrected, recovery: F.recovery(scored: false), generatedAt: later))
        #expect(unscorable.readiness == nil)
        let resolved = ReportStickiness.resolve(new: unscorable, previous: [first], shown: shown)
        #expect(resolved.readiness == first.readiness)
        #expect(resolved.haze == first.haze && resolved.confidence == first.confidence)
        #expect(resolved.revision == ReportRevision(shownTier: .go, recomputedTier: nil, reason: .whoopRescored, at: later))
        #expect(resolved.coverage == unscorable.coverage)
    }

    @Test("粘性：引擎升版全量重算 → 历史报告带 engineUpgraded（上过屏的档照样粘住；没上过屏、档没变也标注）")
    func engineUpgrade() {
        let upgraded = EngineVersions(model: "2.12.0", age: "3.3.0", scene: "3.3.0", action: "", insights: Insights.version)
        let recomputed = F.report(tier: .within, generatedAt: later, versions: upgraded)
        let shownResolved = ReportStickiness.resolve(new: recomputed, previous: [first], shown: shown)
        #expect(shownResolved.displayTier == .go)
        #expect(shownResolved.revision == ReportRevision(shownTier: .go, recomputedTier: .steady, reason: .engineUpgraded, at: later))
        let unchanged = F.report(tier: .above, generatedAt: later, versions: upgraded)
        #expect(ReportStickiness.resolve(new: unchanged, previous: [first], shown: shown).revision?.reason == .engineUpgraded)
        let neverShown = ReportStickiness.resolve(new: recomputed, previous: [first], shown: nil)
        #expect(neverShown.displayTier == .steady)
        #expect(neverShown.revision == ReportRevision(shownTier: nil, recomputedTier: .steady, reason: .engineUpgraded, at: later))
        // 只换了动作 / 场景的版本不算升版。
        let actionOnly = EngineVersions(model: "2.11.0", age: "3.3.0", scene: "3.9.0", action: "1.1.0", insights: Insights.version)
        #expect(!ReportStickiness.versionsDiffer(F.versions, actionOnly))
    }

    @Test("Sticky (1.3.0): a shown Go, then a recompute that shows Recover without a band → Go stays, the revision records Recover, bandUnavailable goes with the recomputed sustained tier; the explanation keeps it")
    func bandlessRecomputeSticks() throws {
        let bandless = DailyReportBuilder.build(F.inputs(
            kind: .corrected, output: F.output(band: .unavailable, rolling: nil, yellow: true), weekNights: 2, generatedAt: later
        ))
        #expect(bandless.readiness?.bandUnavailable == .weekWindowThin)
        let resolved = ReportStickiness.resolve(new: bandless, previous: [first], shown: shown)
        let readiness = try #require(resolved.readiness)
        #expect(readiness.displayTier == .go && readiness.sustainedTier == .recover && readiness.bandUnavailable == .weekWindowThin)
        #expect(resolved.revision == ReportRevision(shownTier: .go, recomputedTier: .recover, reason: .whoopRescored, at: later))
        #expect(resolved.haze == .clear && resolved.confidence == .low)
        let inputs = ReadinessInputs(hrvBand: nil, measured: [], logged: [], previousDisplayTiers: [.steady])
        let explained = try #require(bandless.explained(by: inputs).readiness)
        #expect(explained.bandUnavailable == .weekWindowThin && explained.displayTier == .recover)
        #expect(explained.tierChange?.to == .recover)
    }

    @Test("粘性：「身体不适」标签的有无变了 → userTagged")
    func userTagged() {
        let unwell = OffSignalSummary(
            grade: .none, channelsOutOfRange: [], consecutiveNights: 0, everydayReasons: [], showsGenericReasons: false,
            userMarkedUnwell: true, alignedWithAlert: true
        )
        let tagged = DailyReportBuilder.build(F.inputs(output: F.output(band: .within), offSignal: unwell, generatedAt: later))
        #expect(ReportStickiness.resolve(new: tagged, previous: [first], shown: shown).revision?.reason == .userTagged)
    }

    @Test("dailyReport 事件 JSON 往返（CanonicalJSON，含修订）逐位相同")
    func eventRoundTrip() throws {
        let resolved = ReportStickiness.resolve(new: F.report(tier: .below, kind: .corrected, generatedAt: later), previous: [first], shown: shown)
        let data = try CanonicalJSON.encode(resolved)
        #expect(try CanonicalJSON.decode(DailyReport.self, from: data) == resolved)
        #expect(try CanonicalJSON.encode(CanonicalJSON.decode(DailyReport.self, from: data)) == data)
        let mark = ReportShown(reportGeneratedAt: first.generatedAt, displayTier: .go)
        #expect(try CanonicalJSON.decode(ReportShown.self, from: CanonicalJSON.encode(mark)) == mark)
        #expect(DailyReport.eventKind == "dailyReport" && ReportShown.eventKind == "dailyReportShown")
    }

    @Test("补齐（enriched）只换动作行、打卡、身体年龄、数据说明与动作版本；决定画面的字段与生成时刻原样")
    func enrichmentKeepsDisplay() {
        let resolved = ReportStickiness.resolve(new: F.report(tier: .below, kind: .corrected, generatedAt: later), previous: [first], shown: shown)
        let action = ActionLineFact(actionKey: "A", variant: 1, sourceKey: "stepsBelow", parameter: 20, basisDays: nil)
        let enriched = resolved.enriched(
            bodyAge: nil, action: action, feel: nil, dataNotes: [DataNote(kind: .crossSourceShifted)], actionVersion: "1.1.0"
        )
        #expect(enriched.readiness == resolved.readiness && enriched.haze == resolved.haze && enriched.confidence == resolved.confidence)
        #expect(enriched.revision == resolved.revision && enriched.generatedAt == resolved.generatedAt)
        #expect(enriched.action == action && enriched.dataNotes.map(\.kind) == [.crossSourceShifted])
        #expect(enriched.versions.action == "1.1.0" && enriched.versions.model == resolved.versions.model)
    }
}
