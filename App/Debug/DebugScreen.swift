#if DEBUG
import AppCore
import SwiftUI

/// 调试页（仅 DEBUG 构建；`docs/field-validation.md` 第 0 项的工具）：WHOOP 连接状态、首次回填状态、第 0 项周期模型核对、最新结算、
/// 最新场景快照的六个参数、今天的 reload 计数、最近 20 条事件（degraded 标橙），外加手动结算一次、手动接着回填一次。
/// 这里不受「无数字原则」约束——它是开发者核对数据的地方，Release 构建里没有这一页。
struct DebugScreen: View {
    let environment: AppEnvironment
    @State private var report: DebugReport?
    @State private var lastRun: String?
    @State private var isRunning = false

    var body: some View {
        List {
            Section {
                Button(isRunning ? "正在结算…" : "手动结算一次并刷新场景") {
                    Task { await runSettlement() }
                }
                .disabled(isRunning)
                if let lastRun {
                    Text(lastRun).font(.footnote).textSelection(.enabled)
                }
                Button(isRunning ? "正在回填…" : "接着回填一次（规格 11.3）") {
                    Task { await runBackfill() }
                }
                .disabled(isRunning)
                if let report {
                    LabeledContent("WHOOP", value: WhoopConnectionSection.statusText(report.whoopState))
                    rowView(report.backfill)
                    LabeledContent("读取时刻") {
                        Text(report.generatedAt, format: .dateTime.hour().minute().second())
                    }
                }
                if let failure = report?.failure {
                    Text("读库失败：\(failure)").font(.footnote).foregroundStyle(.red)
                }
            }
            if let report {
                rows("周期模型核对（第 0 项）", report.cycleModel)
                rows("最新结算", report.settlement)
                rows("最新场景快照", report.scene)
                rows("今天的 reload 计数", report.reloads)
                Section("最近 \(report.events.count) 条事件") {
                    ForEach(report.events) { event in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(event.kind).font(.caption.bold())
                                    .foregroundStyle(event.isDegraded ? .orange : .primary)
                                Spacer()
                                Text(event.recordedAt, format: .dateTime.month().day().hour().minute())
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            if !event.cycleID.isEmpty {
                                Text(event.cycleID).font(.caption2.monospaced()).foregroundStyle(.secondary)
                            }
                            Text(event.summary).font(.caption2.monospaced())
                        }
                        .textSelection(.enabled)
                    }
                }
            }
        }
        .navigationTitle("调试")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
    }

    @ViewBuilder
    private func rows(_ title: String, _ rows: [DebugRow]) -> some View {
        Section(title) {
            if rows.isEmpty {
                Text("还没有").foregroundStyle(.secondary)
            }
            ForEach(rows) { row in
                rowView(row)
            }
        }
    }

    /// 一行「名称 — 值」，核对项带红绿标记。
    private func rowView(_ row: DebugRow) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let verdict = row.verdict {
                    Image(systemName: verdict ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(verdict ? .green : .red)
                }
                Text(row.label).font(.caption).foregroundStyle(.secondary)
            }
            Text(row.value).font(.callout.monospaced())
        }
        .textSelection(.enabled)
    }

    private func reload() async {
        report = await environment.debugReport()
    }

    private func runBackfill() async {
        isRunning = true
        lastRun = await environment.runManualBackfill()
        isRunning = false
        await reload()
    }

    private func runSettlement() async {
        isRunning = true
        lastRun = await environment.runManualSettlement()
        isRunning = false
        await reload()
    }
}
#endif
