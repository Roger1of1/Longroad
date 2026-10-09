import AgeEngine
import Foundation

/// 寿命表用哪个区域（规格 6.6「RLE 取用户所在地寿命表」；Task 5 传下的疑问：区域来源按 locale 定还是设置页）。
///
/// 裁定（阶段 3 Task 11，2026-09-19）：**设置页显式选择 > 设备「地区」（`Locale.region`）> `LifeTable.fallbackRegion`（WORLD）。**
/// 用「地区」而不是「语言」：期望寿命反映的是**居住地人群**的死亡率（医疗、环境），与界面语言无关——
/// 在美国用中文的用户（`zh_US`：语言 zh、地区 US）应该用 US 表，不是 CN 表；设备的「地区」设置（系统设置 → 通用 →
/// 语言与地区 → 地区）正是「我在哪」的既有答案，用户不必另填。地区不在内置五区域（CN / US / JP / GB / WORLD）时回退 WORLD
///（`AgeParameters.Microlife.LifeTables.fallbackRegion`），其 k 比各国表高约 10–20%（Task 5 报告），方法页要写明可在设置页改。
public enum LifeTableRegion {

    /// 解析出的区域一定在 `available` 里（默认为 `LifeTable.bundledRegions`）。
    /// `settings.lifeTableRegion` 非 nil 但不在可用集合里（旧版本存的、或资源缩减）→ 按没选处理，走 locale。
    public static func resolve(
        settings: ProfileSettings,
        locale: Locale,
        available: [String] = LifeTable.bundledRegions
    ) -> String {
        let candidates = Set(available)
        if let chosen = settings.lifeTableRegion?.uppercased(), candidates.contains(chosen) {
            return chosen
        }
        if let region = locale.region?.identifier.uppercased(), candidates.contains(region) {
            return region
        }
        return LifeTable.fallbackRegion
    }

    /// 解析区域并取内置表；内置表里没有（资源损坏）时回退 `LifeTable.fallbackRegion`，再没有就抛出（资源缺失是编程错误级别的故障）。
    public static func table(settings: ProfileSettings, locale: Locale) throws -> LifeTable {
        let region = resolve(settings: settings, locale: locale)
        do {
            return try LifeTable.bundled(region: region)
        } catch {
            return try LifeTable.bundled(region: LifeTable.fallbackRegion)
        }
    }
}
