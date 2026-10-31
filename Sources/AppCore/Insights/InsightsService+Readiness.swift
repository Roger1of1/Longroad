import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

/// 准备度解释的接线（阶段 7 Task 20，裁定 R-P7-29）：报告核心在结算时建好（`ReportInputs.readiness` 为 nil，与 T19 相同），解释在**补齐**
/// 这一步换上——按此刻最新那一份的显示档排（`ReportStickiness` 粘住的档也照它排），晚到的打卡与导入的 journal 下一次补齐就带上。
///
/// 取数（一次读齐，逐份报告用纯函数 `readinessInputs(for:context:options:)`）：
/// - **测到的**：夜序列与图表同一份（`seriesInputs(days:)` → `SeriesInputsAssembler`），截到这份报告的那一夜，交给
///   `ReadinessInputsBuilder.measured`（范围全部与图表上的带同一口径）；
/// - **记下的与标签**：这份报告醒来那天最后一条打卡（感觉 1、2）、报告的「身体不适」标记、导入的 journal 在前一行的周期答「是」的饮酒 /
///   晚间咖啡因（`ExperimentAnalysisInputsBuilder.journalAnswers`，与实验的调节项同一对齐；前一行是占位行时没有答案）、当夜的有效标签；
/// - **之前的显示档**：夜锚点日早于这份报告的每个周期最后一份报告里有档的，按日升序。
///
/// 这份报告的夜不在序列里（库里没有它的周期）或读库失败 → 解释原样不动（不清掉已有的）。
extension InsightsService {

    /// journal 往回多读几天：前一个周期的起点可能在报告日之前两天（跨时区的短周期），再留一天余量。
    static let journalLookbackDays = 3

    /// 解释要读的库。
    struct ReadinessContext: Sendable {
        /// 夜序列（`SeriesInputsAssembler`），窗 = 请求的日加上引导期。
        let nights: [SeriesInputs.Night]
        /// The same nights prepared once for measuring at any of them (31 October 2026, `ReadinessInputsBuilder.NightHistory`):
        /// a history rebuild measures every report's night on it instead of on a copy of the nights up to it.
        let history: ReadinessInputsBuilder.NightHistory
        /// 每个周期最后一份报告（之前的显示档从这里取）；升版重算历史时逐份换成新写的。
        var reports: [CycleID: DailyReport]
        /// 导入的 journal：饮酒、晚间咖啡因（cycleID → 是否答「是」）。
        let alcohol: [String: Bool]
        let lateCaffeine: [String: Bool]
        /// 库里全部打卡。
        let checkIns: [FeelCheckIn]
    }

    /// 读齐 `days` 上的解释要读的库。
    func readinessContext(days: ClosedRange<LocalDay>) async throws -> ReadinessContext {
        let reports = try await DailyReportLog.latestReports(store: store)
        let series = try await seriesInputs(days: days, reports: reports)
        let from = Date(timeIntervalSince1970: TimeInterval(days.lowerBound.dayNumber - Self.journalLookbackDays) * 86_400)
        let to = Date(timeIntervalSince1970: TimeInterval(days.upperBound.dayNumber + 2) * 86_400)
        let cycles = try await store.cycles(from: from.addingTimeInterval(-2 * 86_400), to: to)
        let tags = try await store.journalTags(from: from, to: to)
        return ReadinessContext(
            nights: series.nights,
            history: ReadinessInputsBuilder.NightHistory(nights: series.nights),
            reports: Dictionary(reports.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later }),
            alcohol: ExperimentAnalysisInputsBuilder.journalAnswers(.alcohol, tags: tags, cycles: cycles),
            lateCaffeine: ExperimentAnalysisInputsBuilder.journalAnswers(.caffeineLate, tags: tags, cycles: cycles),
            checkIns: try await FeelCheckInService.checkIns(store: store)
        )
    }

    /// 同上；读库失败记日志、给 nil（解释原样不动）。
    func readinessContextIfReadable(days: ClosedRange<LocalDay>) async -> ReadinessContext? {
        do {
            return try await readinessContext(days: days)
        } catch {
            logger.error("准备度解释读库失败，解释不动：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// `report` 的解释输入（类型注释）。没有准备度（haze 全）或它的夜不在序列里 → nil。纯函数。
    static func readinessInputs(for report: DailyReport, context: ReadinessContext, options: BaselineOptions) -> ReadinessInputs? {
        guard report.readiness != nil,
              let index = context.nights.lastIndex(where: { $0.row.cycleID == report.cycleID }) else { return nil }
        // Bit for bit `measured(nights: Array(context.nights[...index]), options:)` (`ReadinessInputsBuilder.measured(history:at:)`).
        let measured = ReadinessInputsBuilder.measured(history: context.history, at: index, options: options)
        let previousCycle = index > 0 ? context.nights[index - 1].row.cycleID.rawValue : nil
        let checkIn = FeelCheckInRules.effective(FeelCheckInRules.checkIns(for: report, in: context.checkIns)).last
        let logged = ReadinessInputsBuilder.logged(
            latestCheckIn: checkIn,
            userMarkedUnwell: report.offSignal.userMarkedUnwell,
            loggedAlcohol: previousCycle.flatMap { context.alcohol[$0] } == true,
            loggedLateCaffeine: previousCycle.flatMap { context.lateCaffeine[$0] } == true,
            labels: context.nights[index].row.labels
        )
        let previousTiers = context.reports.values
            .filter { $0.cycleID != report.cycleID && $0.day < report.day }
            .sorted { ($0.day, $0.cycleID.rawValue) < ($1.day, $1.cycleID.rawValue) }
            .compactMap(\.displayTier)
        return ReadinessInputs(
            hrvBand: measured.hrvBand, measured: measured.measured, logged: logged, previousDisplayTiers: previousTiers
        )
    }

    /// 有上下文、且取得到这份报告的解释输入 → 换上解释；否则原样。纯函数。
    static func explaining(_ report: DailyReport, context: ReadinessContext?, options: BaselineOptions) -> DailyReport {
        guard let context, let inputs = readinessInputs(for: report, context: context, options: options) else { return report }
        return report.explained(by: inputs)
    }

    /// 打卡之后重给这个周期报告的解释（打卡是「记下的」之一）：只换解释，别的不动；没有报告、读库失败都什么也不做。
    public func refreshExplanation(cycleID: CycleID, at: Date) async {
        do {
            guard let current = try await DailyReportLog.latest(store: store, cycleID: cycleID),
                  let context = await readinessContextIfReadable(days: current.day...current.day) else { return }
            let options = sources.baselineOptions
            try await DailyReportLog.update(cycleID: cycleID, at: at, store: store) { latest in
                Self.explaining(latest, context: context, options: options)
            }
        } catch {
            logger.error("打卡后更新准备度解释失败：\(String(describing: error), privacy: .public)")
        }
    }
}
