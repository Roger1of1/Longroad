import AgeEngine
import AppPresentation
import SwiftUI

/// 地区选择器（阶段 6 裁定 R-P6-16）：一个选择器写 `lifeTableRegion`（寿命表与公共假日）；nil = 跟随设备地区。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 6 只改 body 与私有成员。设置的「You」页与引导的档案步都嵌它。
/// 缺省项写明这台 iPhone 的地区解析出来是哪一个（`ProfileSettingsModel.deviceDefaultRegion`：设备「地区」不在内置表里时是世界平均）；
/// 区域名按界面语言显示（`Locale.localizedString(forRegionCode:)`）。菜单式选择器不在 `Form` 里时不显示自己的标签，外包一层
/// `LabeledContent`，两处都看得出这是哪一项。
struct RegionPicker: View {
    @Binding var selection: String?
    @Environment(\.locale) private var locale

    var body: some View {
        LabeledContent("settings.region.title") {
            Picker("settings.region.title", selection: $selection) {
                matchDeviceText
                    .tag(String?.none)
                ForEach(LifeTable.bundledRegions, id: \.self) { region in
                    regionText(region)
                        .tag(String?.some(region))
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
        }
        .accessibilityIdentifier(AccessibilityID.Settings.regionPicker)
    }

    /// 缺省项：设备「地区」（`Locale.current`，不是界面语言）解析出的区域。
    private var matchDeviceText: Text {
        let resolved = ProfileSettingsModel.deviceDefaultRegion(locale: .current)
        if resolved == LifeTable.fallbackRegion {
            return Text("settings.region.matchDeviceWorld")
        }
        return Text("settings.region.matchDevice \(regionName(resolved))")
    }

    private func regionText(_ region: String) -> Text {
        if region == LifeTable.fallbackRegion {
            return Text("settings.region.world")
        }
        return Text(verbatim: regionName(region))
    }

    /// 区域码的本地名（按界面语言）；系统给不出时退回区域码本身。
    private func regionName(_ region: String) -> String {
        locale.localizedString(forRegionCode: region) ?? region
    }
}
