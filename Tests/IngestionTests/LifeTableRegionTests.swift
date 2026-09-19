import AgeEngine
import Foundation
import Testing
@testable import Ingestion

@Suite("寿命表区域来源")
struct LifeTableRegionTests {

    @Test("设置页显式选择优先；否则按设备「地区」（不是语言）；都不在内置集合时回退 WORLD")
    func precedence() {
        let zhUS = Locale(identifier: "zh_US")   // 在美国用中文
        #expect(LifeTableRegion.resolve(settings: ProfileSettings(), locale: zhUS) == "US")
        #expect(LifeTableRegion.resolve(settings: ProfileSettings(lifeTableRegion: "CN"), locale: zhUS) == "CN")
        #expect(LifeTableRegion.resolve(settings: ProfileSettings(), locale: Locale(identifier: "de_DE")) == LifeTable.fallbackRegion)
        #expect(LifeTable.fallbackRegion == "WORLD")
        // 设置页存了一个已不在内置集合里的区域 → 按没选处理，走 locale。
        #expect(LifeTableRegion.resolve(settings: ProfileSettings(lifeTableRegion: "FR"), locale: Locale(identifier: "ja_JP")) == "JP")
        // 大小写不敏感。
        #expect(LifeTableRegion.resolve(settings: ProfileSettings(lifeTableRegion: "gb"), locale: zhUS) == "GB")
    }

    @Test("解析出的区域能取到内置表")
    func bundledTable() throws {
        let table = try LifeTableRegion.table(settings: ProfileSettings(), locale: Locale(identifier: "zh_US"))
        #expect(table.region == "US")
        let fallback = try LifeTableRegion.table(settings: ProfileSettings(), locale: Locale(identifier: "de_DE"))
        #expect(fallback.region == "WORLD")
    }
}
