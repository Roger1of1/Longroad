import AppCore
import Foundation
import UIKit

extension AppEnvironment {
    /// 用户主动分享的脱敏诊断报告（阶段 5 C 线，TestFlight / 客服用）：库里的事件计数、降级 key、结算结果、WHOOP 请求与限流统计、
    /// 回填进度、后台刷新与代际闸计数、最近的 MetricKit 摘要——不含健康数值、标识符与细于「日」的时刻（`DiagnosticsReportBuilder`）。
    /// Since 29 December 2026 also what became of each moving widget's last timeline (`DrawnFigureReceipt`), so that one that stands still says why.
    /// 只在用户点「分享诊断」时生成（设置 › 数据 › 运行报告：先预览、再经系统分享面板，阶段 6 T8），本 app 不上传。
    func diagnosticsReport() async -> String {
        let bundle = Bundle.main
        let environment = DiagnosticsEnvironment(
            appVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            buildNumber: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown",
            deviceModel: Self.deviceModelIdentifier(),
            // 系统名与版本；不取 `UIDevice.name`（用户给设备起的名字）。
            osVersion: UIDevice.current.systemName + " " + UIDevice.current.systemVersion
        )
        var inputs = await DiagnosticsCollector.collect(
            store: store, defaults: defaults, environment: environment,
            traffic: whoopTraffic?.snapshot(), backfill: await backfill.progress(), pipeline: await pipelineGate.statistics(),
            archive: metricKitArchive, healthSources: try? await health.sourceReport(now: now()),
            now: now(), calendar: calendar
        )
        // Public build: no WHOOP section in the report the person previews and shares.
        inputs.includesWhoop = whoopAvailable
        inputs.movingWidgets = DrawnFigureRecordFiles.receipts().map { widget, receipt in
            MovingWidgetReportRow(
                widget: widget, build: receipt.build, day: WhoopRequestBudget.dayKey(for: receipt.made, calendar: calendar),
                weight: receipt.weight.rawValue + (receipt.isFirm ? " (firm)" : ""), entries: receipt.entries, drawn: receipt.drawn.count,
                isDrawnWhole: receipt.isDrawnWhole, texts: receipt.texts, still: receipt.still
            )
        }
        return DiagnosticsReportBuilder.markdown(inputs)
    }

    /// 型号标识（`utsname.machine`，如 `iPhone18,1`）。
    private static func deviceModelIdentifier() -> String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
