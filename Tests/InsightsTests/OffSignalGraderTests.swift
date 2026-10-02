import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 计划 Task 21（裁定 R-P7-28、R-P7-E45）：「有点不对劲」三级——likely = 未撤销的红事件期，possible 看黄、门、两通道与连续规则，
/// 日常原因只列测到或记下的。
@Suite("有点不对劲：OffSignalGrader（计划 Task 21）")
struct OffSignalGraderTests {

    private static let loose = OffSignalSettings(threshold: 2.0, consecutive: .anyChannel)
    private static let strict = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel)

    private func night(
        _ t: Int, z: [AcuteChannel: Double] = [:], yellow: Bool = false, red: Bool = false, gate: Bool = false, hot: Bool = false,
        labels: Set<ContextLabel> = [], revoked: Bool = false
    ) -> OffSignalNight {
        OffSignalNight(
            dayIndex: t, baselineZ: z, acuteIsYellow: yellow, cusumIsRed: red, cusumGateWithheld: gate, isHotNight: hot, labels: labels,
            redRevoked: revoked
        )
    }

    @Test("红夜 → likely；红后第 6 天仍 likely、第 7 天不是；撤销的红不算")
    func likelyIsTheRedPeriod() {
        let red = night(10, red: true)
        #expect(OffSignalGrader.grade(tonight: red, history: []).grade == .likely)
        #expect(OffSignalGrader.grade(tonight: night(16), history: [red]).grade == .likely)
        #expect(OffSignalGrader.grade(tonight: night(17), history: [red]).grade == .none)
        #expect(OffSignalGrader.grade(tonight: night(12), history: [night(10, red: true, revoked: true)]).grade == .none)
    }

    @Test("只给 likely（Insights 1.0.0 的生产）：黄、门、两通道都不出 possible；六格下各自出 possible，来源按判定顺序")
    func possibleSources() {
        let yellow = night(5, yellow: true)
        #expect(OffSignalGrader.grade(tonight: yellow, history: [], settings: .likelyOnly).grade == .none, "只给 likely 时不给 possible")
        #expect(OffSignalGrader.grade(tonight: yellow, history: [], settings: Self.strict).cause == .yellow)
        #expect(OffSignalGrader.grade(tonight: night(5, gate: true), history: [], settings: Self.strict).cause == .gateWithheld)
        let two = night(5, z: [.sleepRHR: 2.3, .respiratoryRate: 2.1])
        let result = OffSignalGrader.grade(tonight: two, history: [], settings: Self.strict)
        #expect(result.grade == .possible && result.cause == .twoChannels)
        #expect(result.channels == [.restingHeartRateUp, .respiratoryRateUp])
    }

    @Test("连续：RHR z 2.3 两夜 → possible；只一夜 → none；「任意通道」接受前一夜换了通道，「同一通道」不接受；前一行缺不算连续")
    func consecutiveRules() {
        let previous = night(4, z: [.sleepRHR: 2.3])
        let tonight = night(5, z: [.sleepRHR: 2.3])
        #expect(OffSignalGrader.grade(tonight: tonight, history: [previous], settings: Self.strict).cause == .consecutive)
        #expect(OffSignalGrader.grade(tonight: tonight, history: [], settings: Self.strict).grade == .none)
        let switched = night(4, z: [.respiratoryRate: 2.4])
        #expect(OffSignalGrader.grade(tonight: tonight, history: [switched], settings: Self.strict).grade == .none)
        #expect(OffSignalGrader.grade(tonight: tonight, history: [switched], settings: Self.loose).grade == .possible)
        #expect(OffSignalGrader.grade(tonight: tonight, history: [night(3, z: [.sleepRHR: 2.3])], settings: Self.loose).grade == .none)
        let result = OffSignalGrader.grade(tonight: tonight, history: [previous, night(3, z: [.lnRMSSD: -2.5])], settings: Self.loose)
        #expect(result.consecutiveNights == 3)
    }

    @Test("超出：热夜的皮温不算；ln rMSSD 看 z ≤ −θ；缺 z 的通道既不算超出也不算正常；θ 抬高后 2.3 不再超出")
    func outOfRangeRules() {
        #expect(OffSignalGrader.outChannels(night(1, z: [.skinTemp: 2.5], hot: true), threshold: 2.0).isEmpty)
        #expect(OffSignalGrader.outChannels(night(1, z: [.skinTemp: 2.5]), threshold: 2.0) == [.skinTemperatureUp])
        #expect(OffSignalGrader.outChannels(night(1, z: [.lnRMSSD: -2.1]), threshold: 2.0) == [.hrvDown])
        #expect(OffSignalGrader.outChannels(night(1, z: [.lnRMSSD: 2.5]), threshold: 2.0).isEmpty)
        #expect(OffSignalGrader.outChannels(night(1), threshold: 2.0).isEmpty)
        #expect(OffSignalGrader.outChannels(night(1, z: [.sleepRHR: 2.3]), threshold: 2.5).isEmpty)
    }

    @Test("网格：预注册六格；严格次序 θ 大的更严、同 θ 时「同一通道」更严；生产只给 likely")
    func gridAndOrder() {
        let grid = OffSignalSettings.grid
        #expect(grid.count == 6 && Set(grid).count == 6)
        #expect(grid.map(\.threshold) == [2.0, 2.0, 2.25, 2.25, 2.5, 2.5])
        #expect(Self.loose < Self.strict)
        #expect(Self.strict < OffSignalSettings(threshold: 2.25, consecutive: .anyChannel))
        #expect(grid.max() == OffSignalSettings(threshold: 2.5, consecutive: .sameChannel))
        #expect(!OffSignalSettings.likelyOnly.givesPossible)
        #expect(Set(grid.map(\.label)).count == 6)
    }

    @Test("门的规则（第二次口径，R-P7-E46）：每夜都算；只算起始夜——前一行扣住就不算、前一行缺或没扣住算；不算——门从不是来源，别的来源照判")
    func gateRules() {
        let onset = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel, gate: .onsetOnly)
        let ignored = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel, gate: .ignored)
        let first = night(4, gate: true)
        let second = night(5, gate: true)
        #expect(OffSignalGrader.grade(tonight: second, history: [first], settings: Self.strict).cause == .gateWithheld, "每夜都算")
        #expect(OffSignalGrader.grade(tonight: first, history: [night(3)], settings: onset).cause == .gateWithheld, "起始夜")
        #expect(OffSignalGrader.grade(tonight: first, history: [], settings: onset).cause == .gateWithheld, "前一行缺：算起始")
        #expect(OffSignalGrader.grade(tonight: second, history: [first], settings: onset).grade == .none, "连着扣住的第二夜不算")
        #expect(OffSignalGrader.grade(tonight: second, history: [night(3, gate: true)], settings: onset).cause == .gateWithheld, "隔一行不算连着")
        #expect(OffSignalGrader.grade(tonight: first, history: [], settings: ignored).grade == .none)
        // 门不算时其余来源照判：扣住的夜两通道超出 → possible（两通道）。
        let gatedTwo = night(5, z: [.sleepRHR: 2.3, .respiratoryRate: 2.1], gate: true)
        #expect(OffSignalGrader.grade(tonight: gatedTwo, history: [first], settings: ignored).cause == .twoChannels)
        #expect(OffSignalGrader.grade(tonight: gatedTwo, history: [first], settings: onset).cause == .twoChannels)
        // likely 不随门的规则变。
        #expect(OffSignalGrader.grade(tonight: night(5, red: true, gate: true), history: [], settings: ignored).grade == .likely)
    }

    @Test("第二次口径的网格：二十格互不相同；θ 到 3.0；门只有起始夜与不算；严格次序同 θ、同连续规则时门「不算」更严；最严的是 θ 3.0 · 同一通道 · 门不算")
    func secondGrid() {
        let grid = OffSignalSettings.secondGrid
        #expect(grid.count == 20 && Set(grid).count == 20)
        #expect(Set(grid.map(\.threshold)) == [2.0, 2.25, 2.5, 2.75, 3.0])
        #expect(Set(grid.map(\.gate)) == [.onsetOnly, .ignored])
        let allGive = grid.allSatisfy { $0.givesPossible }
        #expect(allGive)
        #expect(Set(grid.map(\.label)).count == 20)
        #expect(grid.max() == OffSignalSettings(threshold: 3.0, consecutive: .sameChannel, gate: .ignored))
        let onset = OffSignalSettings(threshold: 2.5, consecutive: .sameChannel, gate: .onsetOnly)
        let ignored = OffSignalSettings(threshold: 2.5, consecutive: .sameChannel, gate: .ignored)
        #expect(onset < ignored && !(ignored < onset))
        #expect(OffSignalSettings(threshold: 2.5, consecutive: .sameChannel) < onset, "第一次的「每夜」最松")
        #expect(ignored < OffSignalSettings(threshold: 2.75, consecutive: .anyChannel, gate: .onsetOnly), "θ 先比")
        #expect(OffSignalSettings(threshold: 2.5, consecutive: .anyChannel, gate: .ignored) < onset, "再比连续规则")
        #expect(Set(grid).isDisjoint(with: OffSignalSettings.grid), "与第一次的六格不重")
    }

    @Test("生产（Insights 1.1.0，R-P7-E46）：θ 2.75 · 任意通道 · 门不算——黄出 possible；门扣住本身不出；两通道 z 2.8 出、2.7 不出；前一行换了通道也算连续")
    func productionIsSecondPassCell() {
        #expect(OffSignalSettings.production == OffSignalSettings(threshold: 2.75, consecutive: .anyChannel, gate: .ignored))
        #expect(OffSignalSettings.secondGrid.contains(OffSignalSettings.production))
        #expect(OffSignalGrader.grade(tonight: night(5, yellow: true), history: []).cause == .yellow)
        #expect(OffSignalGrader.grade(tonight: night(5, gate: true), history: []).grade == .none)
        #expect(OffSignalGrader.grade(tonight: night(5, z: [.sleepRHR: 2.8, .respiratoryRate: 2.8]), history: []).cause == .twoChannels)
        #expect(OffSignalGrader.grade(tonight: night(5, z: [.sleepRHR: 2.7, .respiratoryRate: 2.7]), history: []).grade == .none)
        let previous = night(4, z: [.respiratoryRate: 2.9])
        #expect(OffSignalGrader.grade(tonight: night(5, z: [.sleepRHR: 2.8]), history: [previous]).cause == .consecutive)
    }

    @Test("摘要：none 不列原因；≥ possible 列测到或记下的，都没有给通用句；对齐恒 true")
    func summaryAndReasons() {
        let none = OffSignalGrader.grade(tonight: night(1), history: [])
        let quiet = OffSignalGrader.summary(none, reasons: [.travel], userMarkedUnwell: false)
        #expect(quiet == .none, "安静的一天就是 OffSignalSummary.none")
        let likely = OffSignalGrader.grade(tonight: night(1, red: true), history: [])
        let named = OffSignalGrader.summary(likely, reasons: [.travel, .loggedAlcohol], userMarkedUnwell: false)
        #expect(named.everydayReasons == [.travel, .loggedAlcohol] && !named.showsGenericReasons)
        let generic = OffSignalGrader.summary(likely, reasons: [], userMarkedUnwell: false)
        #expect(generic.showsGenericReasons)

        let reasons = EverydayReasonFinder.reasons(
            labels: [.luteal, .late, .travel, .weekend], isHotNight: true, lateWorkout: true, loggedAlcohol: true
        )
        #expect(reasons == [.travel, .lateWorkout, .warmNight, .lateBedtime, .loggedAlcohol, .lutealPhase])
        #expect(EverydayReasonFinder.reasons(labels: [.weekend], isHotNight: false, lateWorkout: false, loggedAlcohol: false).isEmpty)
    }

    @Test("晚锻炼：结束到入睡 < 3 小时才算；入睡之后结束的、没有入睡时刻的都不算")
    func lateWorkout() {
        let onset = Date(timeIntervalSince1970: 1_000_000)
        #expect(EverydayReasonFinder.isLateWorkout(workoutEnds: [onset.addingTimeInterval(-2 * 3_600)], sleepOnset: onset))
        #expect(!EverydayReasonFinder.isLateWorkout(workoutEnds: [onset.addingTimeInterval(-3 * 3_600)], sleepOnset: onset))
        #expect(!EverydayReasonFinder.isLateWorkout(workoutEnds: [onset.addingTimeInterval(600)], sleepOnset: onset))
        #expect(!EverydayReasonFinder.isLateWorkout(workoutEnds: [onset], sleepOnset: nil))
    }
}
