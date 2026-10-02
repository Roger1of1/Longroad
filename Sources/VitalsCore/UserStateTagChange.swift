import Foundation

/// 用户标签的一次改动：`userStateTag` 事件的 detail（阶段 7 Task 15，裁定 R-P7-25；计划第 4.6 节、隐私面第 8 条）。开始、结束、改日子
/// 都落一条 `upsert`（带改动后的整条标签），删除落 `remove`。事件全留，当前的标签在读的时候按事件顺序折叠（`UserStateTagLedger.tags(from:)`）；
/// 随加密备份导出（事件表整表导出，与自评同一待遇）。
public struct UserStateTagChange: Sendable, Equatable, Codable {
    public enum Action: String, Sendable, Equatable, Codable {
        case upsert
        case remove
    }

    /// 事件种类（计划「命名与版本」的新事件种类；detail = `CanonicalJSON` 编码的本类型，记录时刻 = 改动时刻）。
    public static let eventKind = "userStateTag"

    public let action: Action
    public let tag: UserStateTag

    public init(action: Action, tag: UserStateTag) {
        self.action = action
        self.tag = tag
    }
}

/// 用户标签的折叠（纯函数）：`UserStateTagService`（AppCore，写与读）与 `EngineService`（Ingestion，打 FEELING_UNWELL）读同一份。
public enum UserStateTagLedger {

    /// 按事件顺序（调用方按记录时刻升序给）折叠：`upsert` 换成这一条（同 id 的旧版本作废），`remove` 删掉；
    /// 结果按 (开始日, id) 升序——同一组改动无论从哪条路读出来都是同一个数组（引擎比「上次用的标签」时逐项比）。
    public static func tags(from changes: [UserStateTagChange]) -> [UserStateTag] {
        var current: [String: UserStateTag] = [:]
        for change in changes {
            switch change.action {
            case .upsert: current[change.tag.id] = change.tag
            case .remove: current[change.tag.id] = nil
            }
        }
        return sorted(Array(current.values))
    }

    /// 标签的规范次序：(开始日, id) 升序。
    public static func sorted(_ tags: [UserStateTag]) -> [UserStateTag] {
        tags.sorted { ($0.firstDay, $0.id) < ($1.firstDay, $1.id) }
    }
}

extension UserStateTag {
    /// 结束在当地日零点 `day`（早于开始按开始）；其余字段不变。
    public func ending(on day: Date) -> UserStateTag {
        UserStateTag(id: id, kind: kind, firstDay: firstDay, lastDay: max(firstDay, day), createdAt: createdAt, source: source)
    }
}
