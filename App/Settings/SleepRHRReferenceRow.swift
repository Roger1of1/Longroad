import AgeEngine
import AppCore
import AppPresentation
import SwiftUI

/// 睡眠 RHR 参照点（规格 16 第 4 条「设置页可调」）：留空 = 按性别的规格参照（男 60 / 女 64 bpm，占位字写出默认值）。
/// 范围 `AppCoreConstants.Settings.sleepRHRReferenceRange`，越界拒绝并回填（`SleepRHRReferenceMessage`）。键盘的「完成」在页面上。
struct SleepRHRReferenceRow: View {
    @Bindable var model: ProfileSettingsModel
    let editing: FocusState<Bool>.Binding

    var body: some View {
        HStack {
            Text("settings.rhr.title")
            TextField(placeholder, value: $model.rhrInput, format: .number.precision(.fractionLength(0)))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .focused(editing)
            Text(verbatim: "bpm")
                .font(.caption)
                .foregroundStyle(ChromeColors.secondaryText)
            Button("settings.save") {
                editing.wrappedValue = false
                model.saveRHR()
            }
            .buttonStyle(.borderless)
            .disabled(!model.canSaveRHR)
        }
        if let message = model.rhrMessage {
            messageText(message)
                .font(.footnote)
                .foregroundStyle(ChromeColors.secondaryText)
        }
    }

    /// 占位字：读到性别时写出那一档的默认参照点。
    private var placeholder: LocalizedStringKey {
        switch model.facts.sex {
        case .value(.female):
            return "settings.rhr.default \(Int(AgeParameters.Metric.SleepRHR.referenceFemale))"
        case .value(.male):
            return "settings.rhr.default \(Int(AgeParameters.Metric.SleepRHR.referenceMale))"
        case .notRead, .missing:
            return "settings.rhr.defaultUnknown"
        }
    }

    private func messageText(_ message: SleepRHRReferenceMessage) -> Text {
        switch message {
        case .saved:
            return Text("settings.rhr.saved")
        case .resetToDefault:
            return Text("settings.rhr.reset")
        case .outOfRange:
            let range = AppCoreConstants.Settings.sleepRHRReferenceRange
            return Text("settings.rhr.outOfRange \(Int(range.lowerBound)) \(Int(range.upperBound))")
        }
    }
}
