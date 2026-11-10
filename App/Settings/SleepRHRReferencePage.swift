import AgeEngine
import AppCore
import AppPresentation
import SwiftUI

/// 睡眠 RHR 参照点（规格 16 第 4 条「设置页可调」；「You」页上带箭头的一行，样稿没画这一页，按本系统）：页眉「You」、标题、导语；一个数字字段
/// （留空 = 按性别的规格参照，男 60 / 女 64 bpm，占位字写出默认值）与「Save」；结果写成状态行（`SleepRHRReferenceMessage`；越界拒绝并回填，
/// 范围 `AppCoreConstants.Settings.sleepRHRReferenceRange`）。键盘上方一个「Done」收键盘。
/// The field, Save and the outcome are one card under the lead (D-UI-15 carried to settings, 28 October 2026).
struct SleepRHRReferencePage: View {
    @State private var model: ProfileSettingsModel
    @FocusState private var editing: Bool

    /// The page's card (a constant per place).
    private static let cardSeed: Int = 9

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("settings.you.title"),
            title: Text("settings.rhr.title"),
            lead: Text("settings.rhr.footer"),
            identifier: AccessibilityID.Settings.rhrScreen
        ) {
            NotebookCard(seed: Self.cardSeed, bottom: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    CalibrationNumberField(label: Text("settings.rhr.title"), unit: "bpm") {
                        TextField(
                            "settings.rhr.title", value: $model.rhrInput, format: .number.precision(.fractionLength(0)),
                            prompt: CalibrationPrompt.text(placeholder)
                        )
                            .keyboardType(.numberPad)
                            .focused($editing)
                    }
                    Button {
                        editing = false
                        model.saveRHR()
                    } label: {
                        Text("settings.save")
                    }
                    .buttonStyle(.notebookPrimary)
                    .disabled(!model.canSaveRHR)
                    if let message = model.rhrMessage {
                        StatusLine(messageText(message))
                    }
                }
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, NotebookMetrics.pieceTextInset)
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
