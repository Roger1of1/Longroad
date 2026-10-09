import AgeEngine
import AppPresentation
import SwiftUI

/// VO2 max 校准（规格 6.3）：填实验室或跑步测试的实测值；组合根按填入这一刻的手表近 60 天平均估计算出偏差，之后不再重算。
/// 四种结果的提示（`VO2CalibrationMessage`）；越界那句写出可信范围（`AgeParameters.Metric.VO2Max.clampRange`），输入框回填原值。
///
/// 数字键盘没有回车键，而 `TextField(value:format:)` 只在提交（回车或失焦）时才写回绑定——收键盘的「完成」在页面的键盘工具栏上
///（`ProfileSettingsPage`，与 RHR 一行共用一个焦点）。
struct VO2CalibrationRow: View {
    @Bindable var model: ProfileSettingsModel
    let editing: FocusState<Bool>.Binding

    var body: some View {
        HStack {
            Text("settings.vo2.title")
            TextField("settings.vo2.placeholder", value: $model.vo2Input, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .focused(editing)
            Text(verbatim: "mL/kg/min")
                .font(.caption)
                .foregroundStyle(ChromeColors.secondaryText)
            Button("settings.save") {
                editing.wrappedValue = false
                Task { await model.saveVO2() }
            }
            .buttonStyle(.borderless)
            .disabled(!model.canSaveVO2)
        }
        if let offset = model.vo2Offset {
            LabeledContent("settings.vo2.offset") {
                Text(offset, format: .number.precision(.fractionLength(1)).sign(strategy: .always()))
            }
            .font(.footnote)
        }
        if let message = model.vo2Message {
            messageText(message)
                .font(.footnote)
                .foregroundStyle(ChromeColors.secondaryText)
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
