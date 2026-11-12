import AppPresentation
import SceneEngine
import SwiftUI

/// 方法页 § 10「How your forecast has done」的内容（D-UI-10 第 10 条；样稿 `p-meth2`：「The scorecard is the Weather sheet's bars with the
/// second baseline added」）：三条横条——这份预报（钢笔蓝实心）、照抄上一条评分与一直报多云（`ink-3` 斜线，两个简单规则）——各带命中率；
/// 然后是后端的两句（`ForecastScorecardCopy`：命中率与两个基线并列、结论：比两个都准 / 还说不上 / 不如），结论加粗；最后一句小字说多久评一次、
/// 最近一次是哪天、每条评分按当时的设置核对（`SceneConstants.Forecast.Calibration.intervalWeeks`、`ForecastScorecard.evaluatedAt`）。
///
/// 还没有记分卡（可评分的标签不够）只有一句「攒够 N 条后打分」，不画横条；还没读（`lines == nil`）什么也不画。
struct ForecastScorecardSection: View {
    let scorecard: ForecastScorecard?
    let lines: [String]?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let scorecard {
                ForecastScorecardBars(scorecard: scorecard)
                    .padding(.top, 4)
                    .padding(.bottom, 2)
            }
            if let lines {
                ForEach(lines.indices, id: \.self) { index in
                    ScorecardSentence(text: lines[index], isVerdict: scorecard != nil && index == lines.count - 1)
                }
            }
            if let scorecard {
                ScorecardNote(evaluatedAt: scorecard.evaluatedAt)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Methods.forecastScorecard)
    }
}

/// 小字（样稿 `p.small`）：每几周评一次（校准周任务的间隔）、最近一次是哪天、每条评分按当时的设置核对。
private struct ScorecardNote: View {
    let evaluatedAt: Date

    private var weeks: Int {
        SceneConstants.Forecast.Calibration.intervalWeeks
    }

    var body: some View {
        Text("methods.forecastScorecard.note \(weeks) \(evaluatedAt, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())")
            .notebookText(.fine)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 记分卡的一句：正文（15.5）；结论那一句用中等字重（样稿 `p.verdict`）。
private struct ScorecardSentence: View {
    let text: String
    let isVerdict: Bool

    var body: some View {
        if isVerdict {
            Text(verbatim: text)
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(verbatim: text)
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 三条横条（样稿 `.bars`）：预报、照抄上一条、一直报多云。
private struct ForecastScorecardBars: View {
    let scorecard: ForecastScorecard

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ScorecardBarRow(label: Text("methods.forecastScorecard.forecast"), rate: scorecard.forecast.rate, isForecast: true)
            ScorecardBarRow(label: Text("methods.forecastScorecard.persistence"), rate: scorecard.persistence.rate, isForecast: false)
            ScorecardBarRow(label: Text("methods.forecastScorecard.alwaysCloudy"), rate: scorecard.alwaysCloudy.rate, isForecast: false)
        }
    }
}

/// 一条（样稿 `.bar-row`：名字 118 | 横条 | 命中率 36，至少 28 高）：两个简单规则的名字退到次要墨。无障碍字号下名字在上、横条与数在下。
/// 读屏读「This forecast, 72%」，横条不读。
private struct ScorecardBarRow: View {
    let label: Text
    let rate: Double
    let isForecast: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var labelWidth: CGFloat = 118

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    labelText
                    HStack(spacing: 10) {
                        track
                        valueText
                    }
                }
            } else {
                HStack(spacing: 10) {
                    labelText
                        .frame(width: labelWidth, alignment: .leading)
                    track
                    valueText
                }
            }
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .combine)
    }

    private var labelText: some View {
        label
            .notebookFont(NotebookFont.fine)
            .foregroundStyle(isForecast ? NotebookColor.ink.color : NotebookColor.ink2.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var valueText: some View {
        Text(rate, format: .percent.precision(.fractionLength(0)))
            .notebookFont(NotebookFont.listNumber)
            .foregroundStyle(NotebookColor.ink.color)
            .fixedSize()
    }

    private var track: some View {
        ScorecardTrack(fraction: rate, isForecast: isForecast)
            .frame(height: 8)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// 横条本身：`wash-band` 的底，按命中率填到相应宽度——预报钢笔蓝实心，两个简单规则 `ink-3` 的斜线（样稿 `.bar-row.base .fill`）。
private struct ScorecardTrack: View {
    let fraction: Double
    let isForecast: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(NotebookColor.washBand.color)
            if isForecast {
                FractionBar(fraction: fraction)
                    .fill(NotebookColor.pen.color)
            } else {
                HatchLines(spacing: 4)
                    .fill(NotebookColor.ink3.color)
                    .clipShape(FractionBar(fraction: fraction))
            }
        }
    }
}

/// 从左边起、按比例的一段（0…1 之外钳住）。
struct FractionBar: Shape {
    let fraction: Double

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let clamped: CGFloat = CGFloat(min(max(fraction, 0), 1))
        path.addRect(CGRect(x: rect.minX, y: rect.minY, width: rect.width * clamped, height: rect.height))
        return path
    }
}

#if DEBUG
/// 预览：有记分卡（三条横条、两句、小字；句子是占位，不是文案）与还没有记分卡；浅色与深色各一份。
private struct ForecastScorecardPreview: View {
    private let scorecard = ForecastScorecard(
        evaluatedAt: .now, sceneVersion: SceneEngine.version, labels: 48,
        forecast: ForecastHitRate(hits: 35, total: 48), alwaysCloudy: ForecastHitRate(hits: 24, total: 48),
        persistence: ForecastHitRate(hits: 28, total: 48),
        versusAlwaysCloudy: .better, versusPersistence: .better, parameters: .initial
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                ForecastScorecardSection(
                    scorecard: scorecard,
                    lines: ["Over your last 48 energy answers, the weather matched your energy 73% of the time.", "So far the forecast does better."]
                )
                ForecastScorecardSection(scorecard: nil, lines: ["The forecast gets a score once there are 21 energy answers."])
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 20)
            .padding(.top, 24)
        }
        .notebookPage()
    }
}

#Preview("Forecast scorecard, light") {
    ForecastScorecardPreview()
}

#Preview("Forecast scorecard, dark") {
    ForecastScorecardPreview()
        .preferredColorScheme(.dark)
}
#endif
