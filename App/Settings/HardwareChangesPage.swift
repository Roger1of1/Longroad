import AppCore
import AppPresentation
import SwiftUI

/// 「WHOOP device changes」页（阶段 6 裁定 R-P6-15；承接清单第三节「硬件更换」；样稿没画，按本系统）：页眉「You」、标题、导语写更换之后的影响
///（设置页允许数字）；日期选择器（不晚于今天；存当地当天 12:00，`HardwareChangeDay`）与「Record this day」；「Recorded changes」一节按日期降序，
/// 每一行一个「Remove」钢笔链接（索引页没有系统列表的左滑删除）。每次增删经 `ProfileSettingsModel` 写一次 `updateProfileSettings`：
/// 组合根重建引擎，下一次运行全量重放。Two cards (D-UI-15 carried to settings, 28 October 2026): the date and its button, then
/// the recorded days.
struct HardwareChangesPage: View {
    @State private var model: ProfileSettingsModel
    @State private var pickedDate = AppClock.now()

    /// The page's cards (constants per place).
    private static let pickerSeed: Int = 4
    private static let recordedSeed: Int = 11

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("settings.you.title"),
            title: Text("settings.hardwareChanges.title"),
            lead: Text("settings.hardwareChanges.footer"),
            identifier: AccessibilityID.Settings.hardwareChangesScreen
        ) {
            NotebookCard(seed: Self.pickerSeed, top: 12, bottom: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    DatePicker(
                        "settings.hardwareChanges.date", selection: $pickedDate, in: ...model.latestSelectableDate,
                        displayedComponents: .date
                    )
                    .notebookFont(NotebookFont.lead)
                    .foregroundStyle(NotebookColor.ink.color)
                    Button {
                        model.addHardwareChange(on: pickedDate)
                    } label: {
                        Text("settings.hardwareChanges.add")
                    }
                    .buttonStyle(.notebookPrimary)
                    .disabled(!model.canAddHardwareChange(on: pickedDate))
                }
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, NotebookMetrics.pieceTextInset)
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
            IndexSection(mark: .calendar, title: Text("settings.hardwareChanges.recorded"), style: .card(seed: Self.recordedSeed)) {
                recordedRows
            }
        }
    }

    @ViewBuilder
    private var recordedRows: some View {
        let days: [HardwareChangeDay] = model.hardwareChangeDays
        if days.isEmpty {
            RuledRow(title: Text("settings.hardwareChanges.empty"), showsChevron: false)
        } else {
            ForEach(Array(days.enumerated()), id: \.element) { entry in
                HardwareChangeRow(date: model.date(for: entry.element)) {
                    model.removeHardwareChanges(at: IndexSet(integer: entry.offset))
                }
            }
        }
    }
}

/// 登记过的一天：日期（年月日）与一个「Remove」钢笔链接，下面一条横线。读屏：日期是一句，链接是按钮。
private struct HardwareChangeRow: View {
    let date: Date
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(date, format: .dateTime.year().month(.wide).day())
                .notebookFont(NotebookFont.lead)
                .foregroundStyle(NotebookColor.ink.color)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRemove) {
                Text("settings.hardwareChanges.remove")
            }
            .buttonStyle(.notebookLink(.regular))
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .overlay(alignment: .bottom) {
            NotebookRule()
        }
    }
}
