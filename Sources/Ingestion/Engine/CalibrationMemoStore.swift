import Foundation
import ModelEngine

/// AR(1) 校准备忘的持久化形态（审查第三步 S1 第 2 条）：存在 `EngineStateRecord` 的 `"_calibrationMemo"` 一行，
/// `updatedAt = Date.distantPast`——`invalidateDerivedState(fromCycleStart:)` 永远删不到它。它按配置（种子、预算、k、ARL0、
/// **引擎版本**）与裁剪后 φ 的比特键控，是纯函数的记忆：任何历史变化都不会让一条已有条目变错，只会让某些条目不再被用到；
/// 引擎升版本时 `CalibrationMemo` 自己整体作废旧配置的条目。
///
/// **条目上限** `capacity` = 256，超出按插入先后淘汰最旧的。`CalibrationMemo` 的公开接口没有插入顺序（条目按 φ 的比特存、
/// 编码时按比特升序），所以这里在负载里另存一张顺序表 `insertionOrder`（φ 的 bitPattern，最旧在前）；淘汰时经 Codable 往返重建
/// 备忘（`CalibrationMemo` 的 JSON 形状是公开契约：`{"configuration": …, "results": [ARCalibrationResult…]}`，解码按每条的 `phi`
/// 重建键），不改 ModelEngine。一次运行里新增的若干条之间的先后看不到，按比特升序排进表尾——精度到「哪次运行加的」。
/// 为什么 256：一年约 13 次校准、改标另记变体，三年约 35–50 条；256 条（约 10 KB）够十几年，上限只防病态增长。
struct CalibrationMemoStore: Equatable {
    static let featureKey = "_calibrationMemo"
    static let capacity = 256

    /// 引擎运行时 `inout` 传给 `EngineDriving` 的那份备忘。改完调 `absorbRun(previousConfiguration:)` 之前顺序表可能暂时对不上。
    var memo: CalibrationMemo
    /// 条目键（裁剪后 φ 的 bitPattern）的插入先后，最旧在前；与 `memo` 的条目集合一致（`normalize` 保证）。
    private(set) var insertionOrder: [UInt64]

    /// 从状态行负载还原；没有负载或解不开时是空备忘（丢了只是重算，结果不变）。还原后立即规整（顺序表与条目对齐、超限淘汰）。
    init(payload: Data?) {
        var restored = CalibrationMemoStore(memo: CalibrationMemo(), insertionOrder: [])
        if let payload, let record = try? JSONDecoder().decode(Record.self, from: payload) {
            restored = CalibrationMemoStore(memo: record.memo, insertionOrder: record.insertionOrder)
        }
        restored.normalize(previousConfiguration: restored.memo.configuration)
        self = restored
    }

    private init(memo: CalibrationMemo, insertionOrder: [UInt64]) {
        self.memo = memo
        self.insertionOrder = insertionOrder
    }

    /// 一次运行结束：把新条目按比特升序排进顺序表尾、配置换了（`previousConfiguration` = 运行前的配置）就整张表重排，
    /// 再按上限淘汰最旧的。
    mutating func absorbRun(previousConfiguration: CalibrationMemo.Configuration?) {
        normalize(previousConfiguration: previousConfiguration)
    }

    /// 存回状态行的负载（`.sortedKeys`，同一内容同一串字节）。
    func payload() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(Record(memo: memo, insertionOrder: insertionOrder))
    }

    // MARK: - 私有

    private struct Record: Codable {
        let memo: CalibrationMemo
        let insertionOrder: [UInt64]
    }

    /// `CalibrationMemo` 的公开 JSON 形状，用来列出与重建条目。
    private struct Contents: Codable {
        let configuration: CalibrationMemo.Configuration?
        let results: [ARCalibrationResult]
    }

    private mutating func normalize(previousConfiguration: CalibrationMemo.Configuration?) {
        guard let contents = Self.contents(of: memo) else {
            // 编解码自己的类型失败不该发生；保守地清空，下一次运行重新记（结果不变）。
            memo = CalibrationMemo()
            insertionOrder = []
            return
        }
        let keys = contents.results.map(\.phi.bitPattern)
        let present = Set(keys)
        var order: [UInt64]
        if contents.configuration != previousConfiguration {
            order = []
        } else {
            var seen = Set<UInt64>()
            order = insertionOrder.filter { present.contains($0) && seen.insert($0).inserted }
        }
        let known = Set(order)
        order += keys.filter { !known.contains($0) }.sorted()
        if order.count > Self.capacity {
            let kept = Set(order.suffix(Self.capacity))
            order = Array(order.suffix(Self.capacity))
            let rebuilt = Contents(
                configuration: contents.configuration,
                results: contents.results.filter { kept.contains($0.phi.bitPattern) }
            )
            if let data = try? JSONEncoder().encode(rebuilt), let trimmed = try? JSONDecoder().decode(CalibrationMemo.self, from: data) {
                memo = trimmed
            } else {
                memo = CalibrationMemo()
                order = []
            }
        }
        insertionOrder = order
    }

    private static func contents(of memo: CalibrationMemo) -> Contents? {
        guard let data = try? JSONEncoder().encode(memo) else { return nil }
        return try? JSONDecoder().decode(Contents.self, from: data)
    }
}
