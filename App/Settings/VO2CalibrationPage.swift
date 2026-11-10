import AgeEngine
import AppPresentation
import SwiftUI

/// VO2 max 校准（规格 6.3；「You」页上带箭头的一行，样稿没画这一页，按本系统）：页眉「You」、标题、导语（填实验室或跑步测试的实测值；组合根按
/// 填入这一刻的手表近 60 天平均估计算出偏差，之后不再重算）；一个数字字段（Reddit Mono、钢笔蓝下划线、单位 mL/kg/min）与「Save」；
/// 存下的偏差一行；四种结果写成状态行（`VO2CalibrationMessage`；越界那句写出可信范围 `AgeParameters.Metric.VO2Max.clampRange`，输入框回填原值）。
///
/// 数字键盘没有回车键，而 `TextField(value:format:)` 只在提交（回车或失焦）时才写回绑定：键盘上方一个「Done」收键盘；「Save」也先收键盘。
/// The field, Save, the outcome and the offset are one card under the lead (D-UI-15 carried to settings, 28 October 2026).
struct VO2CalibrationPage: View {
    @State private var model: ProfileSettingsModel
    @FocusState private var editing: Bool

    /// The page's card (a constant per place).
    private static let cardSeed: Int = 7

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("settings.you.title"),
            title: Text("settings.vo2.title"),
            lead: Text("settings.vo2.footer"),
            identifier: AccessibilityID.Settings.vo2Screen
        ) {
            NotebookCard(
                seed: Self.cardSeed, bottom: model.vo2Offset == nil ? 16 : 4, endsWithRuledRow: model.vo2Offset != nil
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    CalibrationNumberField(label: Text("settings.vo2.title"), unit: "mL/kg/min") {
                        TextField(
                            "settings.vo2.title", value: $model.vo2Input, format: .number.precision(.fractionLength(0...1)),
                            prompt: CalibrationPrompt.text("settings.vo2.placeholder")
                        )
                            .keyboardType(.decimalPad)
                            .focused($editing)
                    }
                    Button {
                        editing = false
                        Task { await model.saveVO2() }
                    } label: {
                        Text("settings.save")
                    }
                    .buttonStyle(.notebookPrimary)
                    .disabled(!model.canSaveVO2)
                    if let message = model.vo2Message {
                        StatusLine(messageText(message))
                    }
                }
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, NotebookMetrics.pieceTextInset)
                if let offset = model.vo2Offset {
                    NotebookRule()
                        .padding(.top, 18)
                    RuledRow(title: Text("settings.vo2.offset")) {
                        Text(offset, format: .number.precision(.fractionLength(1)).sign(strategy: .always()))
                            .notebookText(.settingValue)
                    }
                }
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("common.done") { editing = false }
            }
        }
    }

    private func messageText(_ message: VO2CalibrationMessage) -> Text {
        switch message {
        case .saved:
            return Text("settings.vo2.saved")
        case .savedWithoutOffset:
            return Text("settings.vo2.savedWithoutOffset")
        case .cleared:
            return Text("settings.vo2.cleared")
        case .outOfRange:
            let range = AgeParameters.Metric.VO2Max.clampRange
            return Text("settings.vo2.outOfRange \(Int(range.lowerBound)) \(Int(range.upperBound))")
        }
    }
}

/// The words an empty calibration field shows ("Not calibrated", "Default 60"): the setting's present state, so they are text
/// to read, in the secondary ink (7.1:1 on a card, 5.8:1 at night). The system's placeholder grey drew them at about 1.7:1 on
/// the card (`settings-vo2_*`, `settings-rhr_*` of the 9 November 2026 Mac round), under the 4.5:1 every text on a card keeps
/// (`NotebookColorTests`); a typed value is in the full ink, so the two still differ.
enum CalibrationPrompt {
    @MainActor
    static func text(_ key: LocalizedStringKey) -> Text {
        Text(key).foregroundStyle(NotebookColor.ink2.color)
    }
}

/// 校准用的数字字段（VO2 与睡眠 RHR 两页共用）：小型大写的名字（读屏不重复读：输入框自己带同一个名字，占位字走 `prompt:`）、
/// 输入（Reddit Mono 17 细，墨色）+
/// 小号单位、1.5 pt 的钢笔蓝下划线，至少 44 高。
struct CalibrationNumberField<Field: View>: View {
    let label: Text
    let unit: String
    let field: Field

    init(label: Text, unit: String, @ViewBuilder field: () -> Field) {
        self.label = label
        self.unit = unit
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            label
                .notebookText(.factLabel)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                field
                    .notebookFont(NotebookFont.settingValue)
                    .foregroundStyle(NotebookColor.ink.color)
                Text(verbatim: unit)
                    .notebookText(.unit)
            }
            .padding(.vertical, 8)
            .frame(minHeight: NotebookMetrics.minimumHitTarget)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotebookColor.pen.color)
                    .frame(height: 1.5)
                    .accessibilityHidden(true)
            }
        }
    }
}
