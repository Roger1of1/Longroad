import Foundation
import ModelEngine

/// 一个区域的期望寿命表（规格 6.6：RLE 取用户所在地寿命表按性别/年龄的剩余寿命期望，随生日自动更新）。
///
/// `ages` 升序（内置表 0, 5, …, 85），`maleRemaining` / `femaleRemaining` 为各年龄点的剩余寿命期望 e_x（年），与 `ages` 等长。
/// 点间线性插值，越界取端值（WHO 表在 85+ 是开区间，>85 岁沿用 85+ 的值）。
public struct LifeTable: Sendable, Equatable, Codable {
    public let region: String
    public let ages: [Int]
    public let maleRemaining: [Double]
    public let femaleRemaining: [Double]

    /// 找不到区域时调用方回退的区域（`AgeParameters.Microlife.LifeTables.fallbackRegion`）。
    public static let fallbackRegion: String = AgeParameters.Microlife.LifeTables.fallbackRegion

    /// 三个数组必须等长且非空、`ages` 严格升序、剩余寿命全部为正有限数；否则是调用方编程错误。
    public init(region: String, ages: [Int], maleRemaining: [Double], femaleRemaining: [Double]) {
        precondition(
            Self.isValid(ages: ages, maleRemaining: maleRemaining, femaleRemaining: femaleRemaining),
            "寿命表必须等长非空、年龄严格升序、剩余寿命为正有限数"
        )
        self.region = region
        self.ages = ages
        self.maleRemaining = maleRemaining
        self.femaleRemaining = femaleRemaining
    }

    // MARK: - 查表

    /// 按性别与年龄取剩余寿命期望（年）：线性插值，越界取端值。
    public func remainingLifeExpectancy(sex: Sex, ageYears: Double) -> Double {
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
        let values = remaining(for: sex)
        let count = ages.count
        guard ageYears > Double(ages[0]) else { return values[0] }
        guard ageYears < Double(ages[count - 1]) else { return values[count - 1] }
        var index = 0
        while index + 1 < count - 1, ageYears >= Double(ages[index + 1]) {
            index += 1
        }
        let x0 = Double(ages[index]), x1 = Double(ages[index + 1])
        let fraction = (ageYears - x0) / (x1 - x0)
        return values[index] + (values[index + 1] - values[index]) * fraction
    }

    private func remaining(for sex: Sex) -> [Double] {
        switch sex {
        case .male: maleRemaining
        case .female: femaleRemaining
        }
    }

    // MARK: - 内置资源

    /// 从包资源 `LifeTables.json` 取指定区域；找不到区域抛 `LifeTableError.regionNotFound`，调用方回退 `fallbackRegion`。
    public static func bundled(region: String) throws -> LifeTable {
        let tables = try catalogue.get()
        guard let table = tables[region] else { throw LifeTableError.regionNotFound(region) }
        return table
    }

    /// 内置资源包含的区域名，升序。
    public static var bundledRegions: [String] {
        ((try? catalogue.get()) ?? [:]).keys.sorted()
    }

    /// 资源只解析一次；解析失败保留原因，每次 `bundled` 都会重新抛出。
    private static let catalogue: Result<[String: LifeTable], LifeTableError> = {
        let name = AgeParameters.Microlife.LifeTables.resourceName
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            return .failure(.resourceUnavailable("缺少资源 \(name).json"))
        }
        do {
            let data = try Data(contentsOf: url)
            let file = try JSONDecoder().decode(LifeTableFile.self, from: data)
            var tables: [String: LifeTable] = [:]
            for entry in file.tables {
                guard isValid(ages: file.ages, maleRemaining: entry.male, femaleRemaining: entry.female) else {
                    return .failure(.resourceUnavailable("区域 \(entry.region) 的表非法"))
                }
                tables[entry.region] = LifeTable(
                    region: entry.region, ages: file.ages, maleRemaining: entry.male, femaleRemaining: entry.female
                )
            }
            return .success(tables)
        } catch {
            return .failure(.resourceUnavailable("解析 \(name).json 失败：\(error)"))
        }
    }()

    /// `Resources/LifeTables.json` 的形状：`source` 记来源 URL 与年份，`ages` 为公共年龄网格，`tables` 逐区域两性别。
    private struct LifeTableFile: Decodable {
        struct Entry: Decodable {
            let region: String
            let male: [Double]
            let female: [Double]
        }
        let source: String
        let year: Int
        let ages: [Int]
        let tables: [Entry]
    }

    // MARK: - Codable（解码时校验，坏 payload 抛错而不是崩溃）

    private enum CodingKeys: String, CodingKey {
        case region, ages, maleRemaining, femaleRemaining
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let region = try container.decode(String.self, forKey: .region)
        let ages = try container.decode([Int].self, forKey: .ages)
        let male = try container.decode([Double].self, forKey: .maleRemaining)
        let female = try container.decode([Double].self, forKey: .femaleRemaining)
        guard Self.isValid(ages: ages, maleRemaining: male, femaleRemaining: female) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: container.codingPath, debugDescription: "LifeTable 数组非法")
            )
        }
        self.init(region: region, ages: ages, maleRemaining: male, femaleRemaining: female)
    }

    private static func isValid(ages: [Int], maleRemaining: [Double], femaleRemaining: [Double]) -> Bool {
        guard !ages.isEmpty, ages.count == maleRemaining.count, ages.count == femaleRemaining.count else { return false }
        guard maleRemaining.allSatisfy({ $0.isFinite && $0 > 0 }), femaleRemaining.allSatisfy({ $0.isFinite && $0 > 0 }) else {
            return false
        }
        for index in 1..<ages.count where ages[index] <= ages[index - 1] {
            return false
        }
        return true
    }
}
