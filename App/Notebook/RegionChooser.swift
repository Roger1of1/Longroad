import AgeEngine
import AppPresentation
import SwiftUI

/// 地区（寿命表与公共假日，裁定 R-P6-16）的名字：行上显示的值与选单里的各项共用一套说法。nil = 跟随这台 iPhone 的「地区」设置
///（`ProfileSettingsModel.deviceDefaultRegion`：设备地区不在内置表里时是世界平均），写明解析出来是哪一个；区域名按界面语言
///（`Locale.localizedString(forRegionCode:)`，系统给不出时退回区域码）。
enum RegionLabel {

    static func text(for region: String?, locale: Locale) -> Text {
        guard let region else { return matchDevice(locale: locale) }
        if region == LifeTable.fallbackRegion {
            return Text("settings.region.world")
        }
        return Text(verbatim: name(region, locale: locale))
    }

    /// 缺省项：设备「地区」（`Locale.current`，不是界面语言）解析出的区域。
    static func matchDevice(locale: Locale) -> Text {
        let resolved: String = ProfileSettingsModel.deviceDefaultRegion(locale: .current)
        if resolved == LifeTable.fallbackRegion {
            return Text("settings.region.matchDeviceWorld")
        }
        return Text("settings.region.matchDevice \(name(resolved, locale: locale))")
    }

    static func name(_ region: String, locale: Locale) -> String {
        locale.localizedString(forRegionCode: region) ?? region
    }
}

/// 选地区的半高弹层（样稿 first-launch 的 region sheet；设置「You」页与引导的档案一步共用）：页边栏 `globe`、标签「Region」+ 小注
/// 「life tables & holidays」、关闭键；一列单选（第一项跟随这台 iPhone，其余是内置的几张表），选中的那一项后面一个钢笔蓝的勾；
/// 底下一句「Used for age comparisons and public holidays.」（decision 12, F7）。点一项即写回并收起（写回经调用方的绑定：`ProfileSettingsModel.region`
/// 每改一次经 `updateProfileSettings` 写一次）。读屏：每一项是按钮，选中的那一项带「已选」。
/// The options and the footnote are one card on the sheet (D-UI-15 carried to the sheets, 28 October 2026); the rule that
/// opened the list on the bare sheet is gone, the card's top edge does that now.
struct RegionSheet: View {
    @Binding var selection: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        DetailSheetFrame(
            mark: .globe,
            label: Text("settings.region.title"),
            stamp: Text("settings.region.stamp"),
            close: NotebookCloseAction(identifier: AccessibilityID.Settings.regionClose, action: { dismiss() }),
            identifier: AccessibilityID.Settings.regionSheet
        ) {
            NotebookCard(seed: Self.cardSeed, placement: .sheetColumn, top: 2, bottom: 16) {
                option(nil)
                ForEach(LifeTable.bundledRegions, id: \.self) { region in
                    option(region)
                }
                Text("settings.region.footer")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// The sheet's card (a constant per place).
    private static let cardSeed: Int = 7

    private func option(_ region: String?) -> some View {
        RegionOptionRow(text: RegionLabel.text(for: region, locale: locale), isChosen: selection == region) {
            selection = region
            dismiss()
        }
    }
}

/// 选单的一项：高 50、下面一条横线；选中的后面一个 22 pt 的钢笔蓝勾。
private struct RegionOptionRow: View {
    let text: Text
    let isChosen: Bool
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var checkSize: CGFloat = NotebookMetrics.smallIcon

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                text
                    .notebookText(.lead, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isChosen {
                    MarkImage(.check)
                        .frame(width: checkSize, height: checkSize)
                        .foregroundStyle(NotebookColor.pen.color)
                }
            }
            .padding(.vertical, 10)
            .frame(minHeight: 50)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotebookColor.rule.color)
                    .frame(height: NotebookMetrics.hairline)
            }
            .contentShape(.rect)
        }
        .buttonStyle(NotebookRowButtonStyle())
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
